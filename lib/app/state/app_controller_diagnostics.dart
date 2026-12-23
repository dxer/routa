part of 'app_controller.dart';

mixin _AppControllerDiagnostics on _AppControllerBase {
  // ---------------------------------------------------------------------------
  // Diagnostics, backup, exit IP
  // ---------------------------------------------------------------------------

  void clearLogs() {
    _telemetry.clearLogs();
  }

  Future<ValidationOutcome> validateConfig() async {
    final compiled = _compile();
    final json = prettyJson(compiled.config);
    final path = '${_repo.runtimeDir}${Platform.pathSeparator}validate.json';
    final file = File(path);
    await file.writeAsString(json, flush: true);
    final check = await _engine.checkConfig(path);
    return ValidationOutcome(
      ok: check.ok,
      output: check.output,
      warnings: compiled.warnings,
      configJson: json,
    );
  }

  /// Serializes the current store as a portable backup payload.
  ///
  /// Credentials that are device-local (Tailscale auth key, WebDAV password)
  /// are stripped so backups can be safely uploaded or shared. Writing files is
  /// left to the system save dialog so exports don't accumulate hidden copies.
  @override
  String buildBackupJson() {
    final now = DateTime.now();
    final safeSettings = state.settings.copyWith(
      tailscaleAuthKey: '',
      webDavPassword: '',
    );
    final data = StoreData(
      settings: safeSettings,
      subscriptions: state.subscriptions,
      scenes: state.scenes,
      customRules: state.customRules,
      customGroups: state.customGroups,
      customRuleSets: state.customRuleSets,
    ).toJson();
    return prettyJson(<String, dynamic>{
      'app': 'routa',
      'exportedAt': now.toIso8601String(),
      ...data,
    });
  }

  Future<bool> importBackup(String text) async {
    try {
      final parsed = AppRepository.parseStoreJson(text);
      // Keep a reversible snapshot of the current state before replacing it.
      try {
        await BackupService.createLocalSnapshot(
          dir: Directory(_repo.backupsDir),
          payload: buildBackupJson(),
          retention: state.settings.backupRetentionCount,
        );
      } catch (_) {}
      if (state.engineStatus == EngineStatus.connected) {
        await _engine.stop();
      }
      // Backups strip device-local secrets; keep the existing values when the
      // imported payload leaves them empty.
      final mergedSettings = parsed.settings.copyWith(
        tailscaleAuthKey: parsed.settings.tailscaleAuthKey.isEmpty
            ? state.settings.tailscaleAuthKey
            : parsed.settings.tailscaleAuthKey,
        webDavPassword: parsed.settings.webDavPassword.isEmpty
            ? state.settings.webDavPassword
            : parsed.settings.webDavPassword,
      );
      final sanitized = _sanitizeSelectedNode(
        mergedSettings,
        parsed.subscriptions,
        parsed.customGroups,
      );
      state = state.copyWith(
        settings: sanitized,
        subscriptions: parsed.subscriptions,
        scenes: parsed.scenes,
        customRules: parsed.customRules,
        customGroups: parsed.customGroups,
        customRuleSets: parsed.customRuleSets,
        clearEngineError: true,
        clearEngineWarning: true,
        clearConfig: true,
        clearExitIp: true,
      );
      _refreshRuleSetAvailability();
      _persist();
      _notify(_t('已从备份恢复配置', 'Configuration restored from backup'));
      unawaited(_prefetchMissingRuleSets());
      return true;
    } catch (e) {
      _notify(_ta('备份解析失败：{0}', 'Invalid backup: {0}', [e]), error: true);
      return false;
    }
  }

  Future<List<NetworkCheckItem>> runNetworkCheck() async {
    final items = <NetworkCheckItem>[];
    final connected = state.engineStatus == EngineStatus.connected;
    items.add(NetworkCheckItem(
      zh: '内核状态',
      en: 'Core status',
      ok: connected,
      detail: connected
          ? '${state.coreVersion ?? 'core'} · ${state.settings.proxyMode.name}'
          : (state.engineError ?? state.engineStatus.name),
    ));

    final delayUrl = state.settings.delayTestUrl;
    final host = Uri.tryParse(delayUrl)?.host ?? 'www.gstatic.com';
    final sw = Stopwatch()..start();
    try {
      final addrs = await InternetAddress.lookup(host).timeout(const Duration(seconds: 5));
      sw.stop();
      items.add(NetworkCheckItem(
        zh: 'DNS 解析',
        en: 'DNS lookup',
        ok: addrs.isNotEmpty,
        detail: addrs.isEmpty ? host : '${addrs.first.address} · ${sw.elapsedMilliseconds} ms',
      ));
    } catch (e) {
      items.add(NetworkCheckItem(zh: 'DNS 解析', en: 'DNS lookup', ok: false, detail: e.toString()));
    }

    final (httpOk, status, httpDetail) = await NetProbe.httpStatus(delayUrl);
    items.add(NetworkCheckItem(
      zh: '网络连通性',
      en: 'Connectivity',
      ok: httpOk,
      detail: status > 0 ? 'HTTP $status · $httpDetail' : httpDetail,
    ));

    if (connected) {
      final map = await detectExitIp(silent: true);
      if (map == null) {
        items.add(const NetworkCheckItem(zh: '出口 IP', en: 'Exit IP', ok: false, detail: 'timeout / blocked'));
      } else {
        final q = map['query']?.toString() ?? '';
        final country = map['country']?.toString() ?? '';
        final city = map['city']?.toString() ?? '';
        items.add(NetworkCheckItem(
          zh: '出口 IP',
          en: 'Exit IP',
          ok: q.isNotEmpty,
          detail: [q, if (country.isNotEmpty) country, if (city.isNotEmpty) city].join(' · '),
        ));
      }
      final node = state.activeNodeTag;
      if (node != null) {
        try {
          final latency = await _engine.clashApi.delay(node, delayUrl, 5000);
          items.add(NetworkCheckItem(
            zh: '当前节点延迟',
            en: 'Active node latency',
            ok: latency != null,
            detail: latency != null ? '$latency ms · $node' : 'timeout · $node',
          ));
        } catch (e) {
          items.add(NetworkCheckItem(zh: '当前节点延迟', en: 'Active node latency', ok: false, detail: e.toString()));
        }
      }
    }
    return items;
  }

  /// Sanitized diagnostic text (no keys, passwords, node credentials or config JSON).
  String buildDiagnosticsReport() {
    final logs = ref.read(telemetryProvider).logs;
    final s = state.settings;
    final lines = <String>[
      'Routa diagnostics',
      'time: ${DateTime.now().toIso8601String()}',
      'platform: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      'engine: ${state.engineStatus.name}${state.engineError == null ? '' : ' (${state.engineError})'}',
      'core: ${state.coreVersion ?? '-'}',
      'mode: ${s.proxyMode.name} | mixed=${s.mixedPort} clash=${s.clashApiPort} allowLan=${s.allowLan}',
      'tun: mtu=${s.tunMtu} strict=${s.tunStrictRoute}',
      'dns: remote=${s.remoteDnsId} direct=${s.directDnsId} fakeIp=${s.fakeIp} ipv6=${s.ipv6}',
      'tailscale: ${s.tailscaleEnabled ? 'on' : 'off'}',
      'subscriptions: ${state.subscriptions.length} (enabled ${state.subscriptions.where((e) => e.enabled).length})',
      ...state.subscriptions.map((sub) => '- ${sub.name}: kind=${sub.kind.name} nodes=${sub.nodes.length} enabled=${sub.enabled}${sub.lastUpdateError == null ? '' : ' lastError=${sub.lastUpdateError}'}'),
      'scenes: ${state.scenes.length} | rules: ${state.customRules.length} | groups: ${state.customGroups.length} | ruleSets: ${state.customRuleSets.length}',
      'memory: core=${ref.read(telemetryProvider).coreMemoryBytes ?? '-'} app=${ref.read(telemetryProvider).processRssBytes ?? '-'}',
      'logs (${logs.length}):',
      ...logs.map((log) => '[${log.time.toIso8601String()}] [${log.level}] [${log.source}] ${log.message}'),
    ];
    return lines.join('\n');
  }

  @override
  Future<Map<String, dynamic>?> detectExitIp({bool silent = false}) async {
    if (state.checkingExitIp) return null;
    state = state.copyWith(checkingExitIp: true);
    final client = ProxyHttp.createIoClient(
      connectionTimeout: const Duration(seconds: 8),
      proxyPort: state.settings.mixedPort,
    );
    try {
      final lang = tr('zh-CN', 'en');
      final req = await client
          .getUrl(
            Uri.parse(
              'http://ip-api.com/json/?fields=status,country,countryCode,regionName,city,query,isp&lang=$lang',
            ),
          )
          .timeout(const Duration(seconds: 8));
      final resp = await req.close().timeout(const Duration(seconds: 10));
      final body = await resp.transform(utf8.decoder).join();
      final json = jsonDecode(body);
      if (json is Map && json['query'] != null) {
        final map = Map<String, dynamic>.from(json);
        if (state.engineStatus == EngineStatus.connected) {
          state = state.copyWith(exitIp: map);
        }
        return map;
      }
      if (!silent) _notify(_t('出口检测失败', 'Exit IP check failed'), error: true);
      return null;
    } catch (e) {
      if (!silent) {
        _notify(
          _t(
            '出口检测失败：连接可能未建立',
            'Exit IP check failed: connection may not be established',
          ),
          error: true,
        );
      }
      return null;
    } finally {
      client.close(force: true);
      state = state.copyWith(checkingExitIp: false);
    }
  }
}
