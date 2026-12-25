import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../models/app_settings.dart';
import '../routing/rule_set_manager.dart';
import '../storage/app_repository.dart';
import '../utils/port_utils.dart';
import '../utils/proxy_http.dart';
import 'android_vpn_channel.dart';
import 'clash_api.dart';
import 'system_proxy.dart';
import 'windows_native.dart';

import '../l10n.dart';

/// Version compiled into the bundled Android libbox AAR. Keep in sync with
/// RoutaVpnState.BUNDLED_CORE_VERSION and tools/core/README.md.
const String bundledCoreVersion = '1.15.0-beta.1.h5';

enum EngineStatus { disconnected, connecting, connected, disconnecting, error }

class EngineStatusInfo {
  const EngineStatusInfo({
    required this.status,
    this.error,
    this.warning,
    this.corePath,
    this.coreVersion,
    this.connectedAt,
  });

  final EngineStatus status;
  final String? error;
  final String? warning;
  final String? corePath;
  final String? coreVersion;
  final DateTime? connectedAt;
}

class CoreCheckResult {
  const CoreCheckResult(this.ok, this.output);
  final bool ok;
  final String output;
}

class _EngineFailure implements Exception {
  _EngineFailure(this.message);
  final String message;
}

/// Owns the core process lifecycle, system proxy hand-off, and all high-frequency
/// telemetry streams. Monitoring streams are only opened on demand so the app
/// stays nearly idle in the background or tray.
class EngineService {
  EngineService({required this.repo, required this.ruleSets}) {
    systemProxy = SystemProxy(
      File(
        '${repo.runtimeDir}${Platform.pathSeparator}system_proxy_backup.json',
      ),
    );
  }

  final AppRepository repo;
  final RuleSetManager ruleSets;
  late final SystemProxy systemProxy;

  final StreamController<EngineStatusInfo> _statusCtrl =
      StreamController<EngineStatusInfo>.broadcast();
  final StreamController<TrafficSample> _trafficCtrl =
      StreamController<TrafficSample>.broadcast();
  final StreamController<List<ConnectionInfo>> _connectionsCtrl =
      StreamController<List<ConnectionInfo>>.broadcast();
  final StreamController<LogEntry> _logCtrl =
      StreamController<LogEntry>.broadcast();

  Stream<EngineStatusInfo> get statusStream => _statusCtrl.stream;
  Stream<TrafficSample> get trafficStream => _trafficCtrl.stream;
  Stream<List<ConnectionInfo>> get connectionsStream => _connectionsCtrl.stream;
  Stream<LogEntry> get logStream => _logCtrl.stream;

  EngineStatusInfo _info = const EngineStatusInfo(
    status: EngineStatus.disconnected,
  );
  EngineStatusInfo get info => _info;

  String? _corePath;
  String? _coreVersion;
  DateTime? _connectedAt;
  String? get corePath => _corePath;
  String? get coreVersion => _coreVersion;

  Process? _process;
  StreamSubscription<String>? _stdoutSub;
  StreamSubscription<String>? _stderrSub;
  bool _intentionalStop = false;
  int _generation = 0;
  int _clashPort = 9090;
  String _clashSecret = '';
  ClashApi? _clashApi;
  int _mixedPort = 7890;
  final List<String> _tail = [];
  final List<LogEntry> _logRing = [];
  static const int maxLogEntries = 500;

  bool _monitoringDesired = false;
  bool _fastConnectionsPoll = false;
  bool _powerSaver = false;
  String _logLevel = 'warn';
  StreamSubscription<TrafficSample>? _trafficSub;
  StreamSubscription<LogEntry>? _logSub;
  Timer? _connectionsTimer;
  Timer? _reconnectTimer;
  bool _pollInFlight = false;
  StreamSubscription<AndroidVpnStatus>? _androidStatusSub;

  List<LogEntry> get bufferedLogs => List.unmodifiable(_logRing);

  Future<void> init() async {
    // Restore the ports from user settings before any core call so a cold start
    // into an already-connected :vpn process talks to the right Clash API.
    final stored = repo.loadStore().settings;
    _clashPort = stored.clashApiPort;
    _mixedPort = stored.mixedPort;
    _powerSaver = stored.powerSaver;
    _clashSecret = _loadOrCreateClashSecret();
    if (Platform.isAndroid) {
      _androidStatusSub = AndroidVpnChannel.statusEvents().listen(
        _onAndroidVpnStatus,
      );
    } else if (await systemProxy.recoverStale()) {
      appendLog(
        'warning',
        'Restored system proxy settings left over from a previous session.',
        'app',
      );
    }
    await detectCore();
  }

  /// Re-reads the native VPN snapshot, e.g. after returning from background
  /// where a state broadcast or network change might have been missed.
  Future<void> refreshAndroidStatus() async {
    if (!Platform.isAndroid) return;
    if (_info.status == EngineStatus.connecting ||
        _info.status == EngineStatus.disconnecting) {
      return;
    }
    final status = await AndroidVpnChannel.getStatus();
    if (_info.status == EngineStatus.connecting ||
        _info.status == EngineStatus.disconnecting) {
      return;
    }
    _onAndroidVpnStatus(status);
  }

  void _onAndroidVpnStatus(AndroidVpnStatus event) {
    if (event.coreVersion != null && event.coreVersion!.isNotEmpty) {
      _coreVersion = event.coreVersion;
    }
    final mapped = switch (event.status) {
      'connecting' => EngineStatus.connecting,
      'connected' => EngineStatus.connected,
      'disconnecting' => EngineStatus.disconnecting,
      'error' => EngineStatus.error,
      _ => EngineStatus.disconnected,
    };
    final reportedPort = activeNativeClashPort(event);
    if (reportedPort != null) {
      // The native service may have moved the controller off a taken port;
      // keep the Dart client pointed at the port the :vpn process really uses.
      // Ignore disconnected/error snapshots: their options still carry the
      // previous session's port and must not overwrite a new start's choice.
      _clashPort = reportedPort;
    }
    if (mapped == EngineStatus.connected) {
      final at = event.connectedAtEpochMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(event.connectedAtEpochMs!);
      _emitStatus(EngineStatus.connected, connectedAt: at);
      if (_monitoringDesired) _startMonitoring();
    } else if (mapped == EngineStatus.disconnected ||
        mapped == EngineStatus.error) {
      _stopMonitoring();
      _emitStatus(mapped, error: event.error);
    } else {
      _emitStatus(mapped);
    }
  }

  Future<void> detectCore() async {
    if (Platform.isAndroid) {
      final status = await AndroidVpnChannel.getStatus();
      final reportedPort = activeNativeClashPort(status);
      if (reportedPort != null) {
        _clashPort = reportedPort;
      }
      _corePath = 'libbox.aar';
      _coreVersion =
          (status.coreVersion != null && status.coreVersion!.isNotEmpty)
          ? status.coreVersion
          : bundledCoreVersion;
      final mapped = switch (status.status) {
        'connecting' => EngineStatus.connecting,
        'connected' => EngineStatus.connected,
        'disconnecting' => EngineStatus.disconnecting,
        'error' => EngineStatus.error,
        _ => EngineStatus.disconnected,
      };
      final at =
          mapped == EngineStatus.connected && status.connectedAtEpochMs != null
          ? DateTime.fromMillisecondsSinceEpoch(status.connectedAtEpochMs!)
          : null;
      _emitStatus(mapped, error: status.error, connectedAt: at);
      return;
    }
    final path = _locateCore();
    String? version;
    if (path != null) {
      try {
        final res = await Process.run(path, [
          'version',
        ]).timeout(const Duration(seconds: 5));
        final out = '${res.stdout}\n${res.stderr}';
        final match = RegExp(r'version\s+(\S+)').firstMatch(out);
        version = match?.group(1);
      } catch (_) {
        version = null;
      }
    }
    _corePath = path;
    _coreVersion = version;
    _emitStatus(_info.status, error: _info.error, warning: _info.warning);
  }

  String? _locateCore() {
    final exeName = Platform.isWindows ? 'routa-core.exe' : 'routa-core';
    final sep = Platform.pathSeparator;
    final candidates = <String>[];
    final envPath = Platform.environment['ROUTA_CORE_PATH'];
    if (envPath != null && envPath.isNotEmpty) candidates.add(envPath);
    final exeDir = File(Platform.resolvedExecutable).parent.path;
    candidates.add('$exeDir$sep$exeName');
    candidates.add('$exeDir${sep}core$sep$exeName');
    candidates.add(
      '${Directory.current.path}${sep}windows${sep}core$sep$exeName',
    );
    candidates.add('${Directory.current.path}${sep}core$sep$exeName');
    candidates.add('${repo.coreDir}$sep$exeName');
    for (final c in candidates) {
      if (File(c).existsSync()) return c;
    }
    return null;
  }

  String _loadOrCreateClashSecret() {
    final file = File(repo.clashSecretPath);
    try {
      if (file.existsSync()) {
        final existing = file.readAsStringSync().trim();
        if (RegExp(r'^[0-9a-f]{32,64}$').hasMatch(existing)) {
          return existing;
        }
      }
    } catch (_) {}
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    final secret = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    try {
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(secret, flush: true);
    } catch (_) {}
    return secret;
  }

  ClashApi get clashApi {
    final current = _clashApi;
    if (current != null &&
        current.port == _clashPort &&
        current.secret == _clashSecret) {
      return current;
    }
    current?.close();
    final next = ClashApi(port: _clashPort, secret: _clashSecret);
    _clashApi = next;
    return next;
  }

  String get clashApiSecret => _clashSecret;
  int get mixedPort => _mixedPort;

  bool get isConnected => _info.status == EngineStatus.connected;
  bool get isBusy =>
      _info.status == EngineStatus.connecting ||
      _info.status == EngineStatus.disconnecting;

  void _emitStatus(
    EngineStatus status, {
    String? error,
    String? warning,
    DateTime? connectedAt,
  }) {
    if (status == EngineStatus.connected) {
      _connectedAt = connectedAt ?? _connectedAt ?? DateTime.now();
      ProxyHttp.setLocalProxyPort(_mixedPort);
    } else {
      _connectedAt = null;
      ProxyHttp.setLocalProxyPort(null);
    }
    _info = EngineStatusInfo(
      status: status,
      error: error,
      warning: warning,
      corePath: _corePath,
      coreVersion: _coreVersion,
      connectedAt: _connectedAt,
    );
    if (!_statusCtrl.isClosed) _statusCtrl.add(_info);
  }

  void appendLog(String level, String message, String source) {
    final entry = LogEntry(
      time: DateTime.now(),
      level: level,
      message: message,
      source: source,
    );
    _logRing.add(entry);
    if (_logRing.length > maxLogEntries) {
      _logRing.removeRange(0, _logRing.length - maxLogEntries);
    }
    if (!_logCtrl.isClosed) _logCtrl.add(entry);
  }

  Future<CoreCheckResult> checkConfig(String configPath) async {
    if (Platform.isAndroid) {
      try {
        final content = await File(configPath).readAsString();
        final (ok, output) = await AndroidVpnChannel.checkConfig(content);
        return CoreCheckResult(ok, output);
      } catch (e) {
        return CoreCheckResult(false, e.toString());
      }
    }
    final core = _corePath;
    if (core == null) {
      return const CoreCheckResult(false, 'Core binary not found');
    }
    try {
      final res = await Process.run(
        core,
        ['check', '-c', configPath],
        workingDirectory: repo.runtimeDir,
      ).timeout(const Duration(seconds: 20));
      final out = '${res.stdout}\n${res.stderr}'.trim();
      return CoreCheckResult(res.exitCode == 0, out);
    } catch (e) {
      return CoreCheckResult(false, e.toString());
    }
  }

  Future<void> start({
    required String configJson,
    required AppSettings settings,
    String? nodeName,
  }) async {
    if (_info.status == EngineStatus.connected ||
        _info.status == EngineStatus.connecting ||
        _info.status == EngineStatus.disconnecting) {
      return;
    }
    final gen = ++_generation;
    _clashPort = settings.clashApiPort;
    _mixedPort = settings.mixedPort;
    _emitStatus(EngineStatus.connecting);

    if (Platform.isAndroid) {
      try {
        if (settings.perAppMode == 'include' && settings.perAppList.isEmpty) {
          throw _EngineFailure(
            'Per-app proxy allow-list mode has no selected applications.',
          );
        }
        final granted = await AndroidVpnChannel.prepareVpn();
        if (gen != _generation) return;
        if (!granted) {
          throw _EngineFailure('VPN permission was denied.');
        }
        // The internal Clash API port can collide with another copy or a
        // shared loopback listener. Pick a free fallback before the core binds
        // and rewrite the compiled controller to match.
        final preferredClashPort = settings.clashApiPort;
        final clashPort = await pickAvailableLoopbackPort(preferredClashPort);
        if (gen != _generation) return;
        _clashPort = clashPort;
        var startConfig = configJson;
        if (clashPort != preferredClashPort) {
          startConfig = withClashApiPort(configJson, clashPort);
          appendLog(
            'warning',
            'Clash API port $preferredClashPort is in use; using $clashPort',
            'app',
          );
        }
        // The native service writes the final config and validates it while
        // starting core; skip the extra temp write/parse round-trip here to
        // shorten connect time on Android.
        appendLog(
          'info',
          'Starting Android VPN service (${_coreVersion ?? 'libbox'})',
          'app',
        );
        await AndroidVpnChannel.startVpn(
          configJson: startConfig,
          perAppMode: settings.perAppMode,
          perAppList: settings.perAppList,
          nodeName: nodeName,
          language: settings.language,
          proxyMode: settings.proxyMode.name,
          notifyShowSpeed: settings.notifyShowSpeed,
          notifyShowNode: settings.notifyShowNode,
          clashApiPort: clashPort,
          clashApiSecret: _clashSecret,
        );
        // Wait briefly for the service to reach connected state or Clash API readiness.
        final deadline = DateTime.now().add(const Duration(seconds: 12));
        while (DateTime.now().isBefore(deadline)) {
          if (gen != _generation) return;
          if (_info.status == EngineStatus.connected) break;
          if (_info.status == EngineStatus.error) {
            throw _EngineFailure(_info.error ?? 'VPN service failed to start.');
          }
          try {
            await clashApi.version();
            _emitStatus(EngineStatus.connected);
            if (_monitoringDesired) _startMonitoring();
            break;
          } catch (_) {
            await Future<void>.delayed(const Duration(milliseconds: 220));
          }
        }
        if (gen != _generation) return;
        if (_info.status != EngineStatus.connected) {
          final st = await AndroidVpnChannel.getStatus();
          if (st.status == 'connected') {
            final at = st.connectedAtEpochMs == null
                ? null
                : DateTime.fromMillisecondsSinceEpoch(st.connectedAtEpochMs!);
            _emitStatus(EngineStatus.connected, connectedAt: at);
            if (_monitoringDesired) _startMonitoring();
            appendLog('info', 'Android VPN connected', 'app');
            return;
          }
          if (st.status == 'error') {
            throw _EngineFailure(st.error ?? 'VPN service failed to start.');
          }
          // Never leave an orphan VPN service when we report a start failure.
          try {
            await AndroidVpnChannel.stopVpn();
          } catch (_) {}
          _emitStatus(
            EngineStatus.error,
            error: 'VPN service did not become ready in time.',
          );
        } else {
          appendLog('info', 'Android VPN connected', 'app');
        }
      } catch (e) {
        if (gen != _generation) return;
        final message = e is _EngineFailure ? e.message : e.toString();
        appendLog('error', message, 'app');
        _emitStatus(EngineStatus.error, error: message);
        // Best-effort cleanup if the VPN service was already requested.
        try {
          await AndroidVpnChannel.stopVpn();
        } catch (_) {}
      }
      return;
    }

    try {
      final core = _corePath ?? (_locateCore());
      if (core == null) {
        throw _EngineFailure(
          'Core binary not found. Place routa-core.exe next to the app or set ROUTA_CORE_PATH.',
        );
      }
      if (Platform.isWindows &&
          settings.tunEnabled &&
          !WindowsNative.isElevated()) {
        throw _EngineFailure(
          'TUN mode on Windows requires administrator privileges.',
        );
      }
      _corePath = core;
      _tail.clear();
      final configFile = File(repo.runtimeConfigPath);
      await configFile.writeAsString(configJson, flush: true);

      final check = await checkConfig(repo.runtimeConfigPath);
      if (gen != _generation) return;
      if (!check.ok) {
        throw _EngineFailure(
          'Configuration check failed${check.output.isEmpty ? '' : ':\n${_truncate(check.output, 800)}'}',
        );
      }

      appendLog(
        'info',
        'Starting core ${_coreVersion ?? ''} on mixed port $_mixedPort',
        'app',
      );
      final proc = await Process.start(
        core,
        ['run', '-c', repo.runtimeConfigPath, '--disable-color'],
        workingDirectory: repo.runtimeDir,
        environment: {
          // Desktop production favours throughput; keep a generous ceiling
          // instead of aggressive GC.
          'GOMEMLIMIT': Platform.isWindows ? '256MiB' : '128MiB',
          'GOGC': '100',
        },
      );
      _process = proc;
      _intentionalStop = false;
      _stdoutSub = proc.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(_handleCoreLine);
      _stderrSub = proc.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(_handleCoreLine);
      unawaited(proc.exitCode.then((code) => _onProcessExit(proc, code)));

      String? ready;
      final deadline = DateTime.now().add(const Duration(seconds: 10));
      while (DateTime.now().isBefore(deadline)) {
        if (gen != _generation) return;
        if (!identical(_process, proc)) break;
        try {
          ready = await clashApi.version();
          break;
        } catch (_) {
          await Future<void>.delayed(const Duration(milliseconds: 160));
        }
      }
      if (gen != _generation) return;
      if (ready == null) {
        final details = _tail.isEmpty
            ? ''
            : '\n${_tail.sublist(_tail.length > 8 ? _tail.length - 8 : 0).join('\n')}';
        throw _EngineFailure('Core did not become ready in time.$details');
      }
      if (!identical(_process, proc)) {
        throw _EngineFailure('Core exited during startup.$_tailSuffix()');
      }

      String? warning;
      if (settings.systemProxy) {
        if (Platform.isWindows) {
          final ok = await systemProxy.apply(port: _mixedPort);
          if (ok) {
            appendLog(
              'info',
              'System proxy set to 127.0.0.1:$_mixedPort',
              'app',
            );
          } else {
            warning = 'Connected, but the system proxy could not be applied.';
            appendLog('warning', warning, 'app');
          }
        }
      }

      _connectedAt = DateTime.now();
      ProxyHttp.setLocalProxyPort(_mixedPort);
      _info = EngineStatusInfo(
        status: EngineStatus.connected,
        warning: warning,
        corePath: _corePath,
        coreVersion: _coreVersion,
        connectedAt: _connectedAt,
      );
      if (!_statusCtrl.isClosed) _statusCtrl.add(_info);
      appendLog('info', 'Connected (core $ready)', 'app');
      if (_monitoringDesired) _startMonitoring();
    } catch (e) {
      if (gen != _generation) return;
      final message = e is _EngineFailure ? e.message : e.toString();
      appendLog('error', message, 'app');
      await _teardownProcess(restoreProxy: true);
      _emitStatus(EngineStatus.error, error: message);
    }
  }

  String _tailSuffix() {
    if (_tail.isEmpty) return '';
    final start = _tail.length > 6 ? _tail.length - 6 : 0;
    return '\n${_tail.sublist(start).join('\n')}';
  }

  Future<void> stop() async {
    if (Platform.isAndroid) {
      _generation++;
      _stopMonitoring();
      _emitStatus(EngineStatus.disconnecting);
      await AndroidVpnChannel.stopVpn();
      _emitStatus(EngineStatus.disconnected);
      appendLog('info', 'Disconnected', 'app');
      return;
    }
    if (_process == null) {
      if (_info.status != EngineStatus.disconnected) {
        _emitStatus(EngineStatus.disconnected);
      }
      await systemProxy.restore();
      return;
    }
    _generation++;
    _intentionalStop = true;
    _stopMonitoring();
    _emitStatus(EngineStatus.disconnecting);
    await systemProxy.restore();
    final proc = _process;
    _process = null;
    if (proc != null) {
      try {
        proc.kill();
        await proc.exitCode.timeout(const Duration(seconds: 3));
      } catch (_) {
        try {
          proc.kill(ProcessSignal.sigkill);
        } catch (_) {}
      }
    }
    await _stdoutSub?.cancel();
    await _stderrSub?.cancel();
    _stdoutSub = null;
    _stderrSub = null;
    _emitStatus(EngineStatus.disconnected);
    appendLog('info', 'Disconnected', 'app');
  }

  Future<void> restart({
    required String configJson,
    required AppSettings settings,
    String? nodeName,
  }) async {
    await stop();
    await start(configJson: configJson, settings: settings, nodeName: nodeName);
  }

  /// Hot-reloads the running core on Android without tearing down the VPN tunnel
  /// (`tunFd`). Falls back to a clean restart on desktop or when not connected.
  Future<void> reload({
    required String configJson,
    required AppSettings settings,
    String? nodeName,
  }) async {
    if (Platform.isAndroid && _info.status == EngineStatus.connected) {
      if (settings.perAppMode == 'include' && settings.perAppList.isEmpty) {
        throw _EngineFailure(
          'Per-app proxy allow-list mode has no selected applications.',
        );
      }
      final reloadConfig = _clashPort == settings.clashApiPort
          ? configJson
          : withClashApiPort(configJson, _clashPort);
      final (ok, output) = await AndroidVpnChannel.checkConfig(reloadConfig);
      if (!ok) {
        final message =
            'Configuration check failed${output.isEmpty ? '' : ':\n${_truncate(output, 800)}'}';
        appendLog('error', 'Hot reload rejected: $message', 'app');
        throw _EngineFailure(message);
      }
      try {
        await AndroidVpnChannel.reloadVpn(
          configJson: reloadConfig,
          perAppMode: settings.perAppMode,
          perAppList: settings.perAppList,
          nodeName: nodeName,
          language: settings.language,
          proxyMode: settings.proxyMode.name,
          notifyShowSpeed: settings.notifyShowSpeed,
          notifyShowNode: settings.notifyShowNode,
          clashApiPort: _clashPort,
          clashApiSecret: _clashSecret,
        );
        appendLog('info', 'Routing configuration hot-reloaded', 'app');
        return;
      } catch (e) {
        appendLog(
          'warning',
          'Hot reload failed ($e), falling back to restart',
          'app',
        );
      }
    }
    await restart(
      configJson: configJson,
      settings: settings,
      nodeName: nodeName,
    );
  }

  Future<void> updateNotificationDisplay({
    required String nodeName,
    required AppSettings settings,
  }) async {
    if (Platform.isAndroid) {
      await AndroidVpnChannel.updateVpnDisplay(
        nodeName: nodeName,
        language: settings.language,
        proxyMode: settings.proxyMode.name,
        notifyShowSpeed: settings.notifyShowSpeed,
        notifyShowNode: settings.notifyShowNode,
        clashApiPort: _clashPort,
        clashApiSecret: _clashSecret,
      );
    }
  }

  void _onProcessExit(Process proc, int code) {
    if (!identical(proc, _process)) return;
    _process = null;
    _stopMonitoring();
    if (_intentionalStop) return;
    unawaited(systemProxy.restore());
    final message = 'Core exited unexpectedly (code $code).${_tailSuffix()}'
        .trim();
    appendLog('error', message, 'app');
    _emitStatus(EngineStatus.error, error: message);
  }

  Future<void> _teardownProcess({required bool restoreProxy}) async {
    _stopMonitoring();
    final proc = _process;
    _process = null;
    if (proc != null) {
      try {
        proc.kill();
      } catch (_) {}
    }
    await _stdoutSub?.cancel();
    await _stderrSub?.cancel();
    _stdoutSub = null;
    _stderrSub = null;
    if (restoreProxy) await systemProxy.restore();
  }

  void _handleCoreLine(String rawLine) {
    final line = rawLine
        .replaceAll(RegExp(r'\x1B\[[0-9;]*[A-Za-z]'), '')
        .trim();
    if (line.isEmpty) return;
    _tail.add(line);
    if (_tail.length > 30) _tail.removeAt(0);
    String level = 'info';
    if (RegExp(r'\b(FATAL|ERROR|PANIC)\b').hasMatch(line)) {
      level = 'error';
    } else if (RegExp(r'\bWARN\b').hasMatch(line)) {
      level = 'warning';
    } else if (RegExp(r'\bDEBUG\b').hasMatch(line)) {
      level = 'debug';
    }
    appendLog(level, line, 'core');
  }

  // ---------------------------------------------------------------------------
  // Monitoring (traffic / logs / connections) — active only while foreground
  // ---------------------------------------------------------------------------

  /// Re-subscribes the core log stream at [level] while connected and viewing
  /// the activity/log page. Leaving the view cancels the stream and resets
  /// back to `warn` to conserve battery and memory.
  void setLogLevel(String level) {
    final normalized = level == 'debug' || level == 'info' ? level : 'warn';
    if (_logLevel == normalized) return;
    _logLevel = normalized;
    if (_fastConnectionsPoll &&
        _monitoringDesired &&
        _info.status == EngineStatus.connected) {
      _restartLogStream();
    }
  }

  void _restartLogStream() {
    final old = _logSub;
    _logSub = null;
    unawaited(old?.cancel());
    _logSub = clashApi
        .logsStream(level: _logLevel)
        .listen(
          (entry) => appendLog(entry.level, entry.message, entry.source),
          onError: (_) {},
        );
  }

  void _stopLogStream() {
    final old = _logSub;
    _logSub = null;
    unawaited(old?.cancel());
  }

  Duration get _connectionsPollInterval {
    if (_powerSaver) {
      return _fastConnectionsPoll
          ? const Duration(seconds: 5)
          : const Duration(seconds: 15);
    }
    return _fastConnectionsPoll
        ? const Duration(milliseconds: 2500)
        : const Duration(seconds: 8);
  }

  void _rescheduleConnectionsPoll() {
    _connectionsTimer?.cancel();
    _connectionsTimer = null;
    if (!_monitoringDesired || _info.status != EngineStatus.connected) return;
    _pollConnections();
    _connectionsTimer = Timer.periodic(
      _connectionsPollInterval,
      (_) => _pollConnections(),
    );
  }

  /// Controls the optional battery saver. When disabled the UI receives full
  /// real-time logs/connections regardless of the active tab; when enabled
  /// polling slows down and the verbose log stream is only kept on the
  /// activity page.
  void setPowerSaver(bool enabled) {
    if (_powerSaver == enabled) return;
    _powerSaver = enabled;
    if (_info.status != EngineStatus.connected || !_monitoringDesired) return;
    _rescheduleConnectionsPoll();
    if (enabled) {
      if (!_fastConnectionsPoll) _stopLogStream();
    } else if (_logSub == null) {
      _restartLogStream();
    }
  }

  /// The activity page needs near-real-time connections and live core logs;
  /// the home card only shows a count, so it polls slower and keeps `/logs`
  /// closed in power-saver mode to cut wakeups and memory churn.
  void setActivityPolling(bool fast) {
    if (_fastConnectionsPoll == fast) return;
    _fastConnectionsPoll = fast;
    if (_monitoringDesired && _info.status == EngineStatus.connected) {
      if (fast) {
        if (_logSub == null) _restartLogStream();
      } else if (_powerSaver) {
        _stopLogStream();
      }
    }
    if (_monitoringDesired &&
        _info.status == EngineStatus.connected &&
        _connectionsTimer != null) {
      _rescheduleConnectionsPoll();
    }
  }

  void setMonitoringDesired(bool desired) {
    if (_monitoringDesired == desired) return;
    _monitoringDesired = desired;
    if (desired) {
      if (_info.status == EngineStatus.connected && _trafficSub == null) {
        _startMonitoring();
      }
    } else {
      _stopMonitoring();
    }
  }

  void _startMonitoring() {
    if (_trafficSub != null || _info.status != EngineStatus.connected) return;
    final api = clashApi;
    _trafficSub = api.trafficStream().listen(
      (sample) {
        if (!_trafficCtrl.isClosed) _trafficCtrl.add(sample);
      },
      onError: (_) {},
      onDone: _onTrafficDone,
    );
    if (_fastConnectionsPoll || !_powerSaver) {
      if (_logSub == null) _restartLogStream();
    } else {
      _stopLogStream();
    }
    _rescheduleConnectionsPoll();
  }

  void _onTrafficDone() {
    _trafficSub = null;
    _logSub?.cancel();
    _logSub = null;
    _connectionsTimer?.cancel();
    _connectionsTimer = null;
    if (_monitoringDesired && _info.status == EngineStatus.connected) {
      _reconnectTimer?.cancel();
      _reconnectTimer = Timer(const Duration(seconds: 2), () {
        if (_monitoringDesired &&
            _info.status == EngineStatus.connected &&
            _trafficSub == null) {
          _startMonitoring();
        }
      });
    }
  }

  void _stopMonitoring() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _connectionsTimer?.cancel();
    _connectionsTimer = null;
    final ts = _trafficSub;
    _trafficSub = null;
    unawaited(ts?.cancel());
    final ls = _logSub;
    _logSub = null;
    unawaited(ls?.cancel());
  }

  Future<void> _pollConnections() async {
    if (_pollInFlight || _info.status != EngineStatus.connected) return;
    _pollInFlight = true;
    try {
      final list = await clashApi.connections();
      if (_info.status == EngineStatus.connected &&
          _monitoringDesired &&
          !_connectionsCtrl.isClosed) {
        _connectionsCtrl.add(list);
      }
    } catch (_) {
      // Keep last snapshot; the next tick retries.
    } finally {
      _pollInFlight = false;
    }
  }

  /// Toggles the Windows system proxy without restarting the running core.
  Future<bool> setSystemProxyEnabled(bool enabled) async {
    if (!Platform.isWindows) return false;
    if (enabled) {
      final ok = await systemProxy.apply(port: _mixedPort);
      if (ok) {
        appendLog('info', 'System proxy set to 127.0.0.1:$_mixedPort', 'app');
      } else {
        appendLog('warning', 'System proxy could not be applied.', 'app');
      }
      return ok;
    }
    await systemProxy.restore();
    appendLog('info', 'System proxy disabled', 'app');
    return true;
  }

  /// Returns the Go core's own runtime memory usage (`inuse` bytes) via Clash API.
  Future<int?> coreMemoryBytes() async {
    if (_info.status == EngineStatus.connected) {
      final inuse = await clashApi.memory();
      if (inuse != null && inuse > 0) return inuse;
    }
    if (Platform.isAndroid) return null;
    final pid = _process?.pid;
    if (pid == null) return null;
    try {
      if (Platform.isWindows) {
        return WindowsNative.processWorkingSetBytes(pid);
      }
      final status = File('/proc/$pid/status');
      if (status.existsSync()) {
        final match = RegExp(r'VmRSS:\s+(\d+)')
            .firstMatch(status.readAsStringSync());
        if (match != null) return int.parse(match.group(1)!) * 1024;
      }
    } catch (_) {}
    return null;
  }

  /// Returns total, UI and :vpn/core process memory bytes.
  Future<({int? total, int? ui, int? vpn})> processMemoryBreakdown() async {
    if (Platform.isAndroid) {
      final info = await AndroidVpnChannel.getMemoryBreakdown();
      if (info != null) {
        return (total: info.total, ui: info.ui, vpn: info.vpn);
      }
    }
    if (Platform.isWindows) {
      final ui = WindowsNative.currentProcessWorkingSetBytes();
      final corePid = _process?.pid;
      final core = corePid == null
          ? null
          : WindowsNative.processWorkingSetBytes(corePid);
      final total = (ui == null && core == null)
          ? null
          : (ui ?? 0) + (core ?? 0);
      return (total: total, ui: ui, vpn: core);
    }
    final total = await processRssBytes();
    return (total: total, ui: null, vpn: null);
  }

  /// Returns total memory across this app's own processes (UI + `:vpn` PSS on
  /// Android, UI + `routa-core.exe` working set on Windows).
  Future<int?> processRssBytes() async {
    if (Platform.isWindows) {
      final ui = WindowsNative.currentProcessWorkingSetBytes();
      final corePid = _process?.pid;
      final core = corePid == null
          ? null
          : WindowsNative.processWorkingSetBytes(corePid);
      if (ui == null && core == null) return null;
      return (ui ?? 0) + (core ?? 0);
    }
    if (!Platform.isAndroid) return null;
    final total = await AndroidVpnChannel.getTotalAppMemoryBytes();
    if (total != null && total > 0) return total;
    try {
      final status = File('/proc/self/status');
      if (status.existsSync()) {
        final match = RegExp(r'VmRSS:\s+(\d+)')
            .firstMatch(status.readAsStringSync());
        if (match != null) return int.parse(match.group(1)!) * 1024;
      }
    } catch (_) {}
    return null;
  }

  Future<void> dispose() async {
    ProxyHttp.setLocalProxyPort(null);
    _clashApi?.close();
    _clashApi = null;
    await _androidStatusSub?.cancel();
    _androidStatusSub = null;
    await stop();
    await _statusCtrl.close();
    await _trafficCtrl.close();
    await _connectionsCtrl.close();
    await _logCtrl.close();
  }

  static String _truncate(String s, int max) =>
      s.length <= max ? s : '${s.substring(0, max)}…';

  /// Converts common low-level Go/Android/Windows errors into concise,
  /// user-actionable messages while preserving the raw reason for logs.
  static String humanizeError(String raw, {bool isZh = true}) {
    final lower = raw.toLowerCase();
    if (lower.contains('vpn permission was denied') ||
        lower.contains('missing vpn permission')) {
      return L10n.resolve(isZh).vpn_permission_denied_please_approve_06fa2b;
    }
    if (lower.contains('address already in use') ||
        lower.contains('only one usage of each socket')) {
      return L10n.resolve(isZh).local_port_is_already_in_use_change_dd1d3a;
    }
    if (lower.contains('core binary not found')) {
      return L10n.resolve(isZh).core_binary_routa_core_exe_not_found_1ff912;
    }
    if (lower.contains('bad certificate') || lower.contains('x509:')) {
      return L10n.resolve(isZh).tls_certificate_verification_failed_343fa2;
    }
    if (lower.contains('no such host')) {
      return L10n.resolve(isZh).dns_lookup_failed_check_network_or_d_fed1e7;
    }
    if (lower.contains('did not become ready in time')) {
      return L10n.resolve(isZh).core_startup_timed_out_check_activit_7fdfe4;
    }
    if (lower.contains('configuration check failed')) {
      return L10n.resolve(isZh).config_validation_failed_open_settin_2e02af;
    }
    if (lower.contains('allow-list mode has no selected applications')) {
      return L10n.resolve(isZh).per_app_allow_list_mode_has_no_apps_0a47ef;
    }
    if (lower.contains('requires administrator privileges') ||
        (lower.contains('wintun') && lower.contains('access is denied')) ||
        (lower.contains('tun') && lower.contains('access is denied'))) {
      return L10n.resolve(isZh).tun_mode_on_windows_requires_adminis_43be45;
    }
    return raw;
  }
}
