// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tray_manager/legacy.dart';
import 'package:window_manager/legacy.dart';

import '../core/engine/android_vpn_channel.dart';
import '../core/l10n.dart';
import '../core/engine/engine_service.dart';
import '../core/engine/windows_startup.dart';
import '../core/models/app_settings.dart';
import 'shell/app_route_restoration.dart';
import 'shell/app_shell.dart';
import 'state/app_controller.dart';
import 'theme/routa_theme.dart';

/// Android 12+ system accent color, resolved once at startup and overridden in
/// main() when available. Falls back to the brand accent when null.
final systemAccentProvider = Provider<Color?>((ref) => null);

/// True when launched with `--minimized` (e.g. from Windows startup Run key).
final startMinimizedProvider = Provider<bool>((ref) => false);

class RoutaApp extends ConsumerStatefulWidget {
  const RoutaApp({super.key});

  @override
  ConsumerState<RoutaApp> createState() => _RoutaAppState();
}

class _RoutaAppState extends ConsumerState<RoutaApp>
    with WidgetsBindingObserver, TrayListener, WindowListener {
  bool _desktopReady = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (Platform.isAndroid) {
      unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final startMinimized =
          Platform.isWindows && ref.read(startMinimizedProvider);
      ref.read(appControllerProvider.notifier).setForeground(!startMinimized);
      if (Platform.isAndroid) {
        unawaited(
          AndroidVpnChannel.setBackgroundRelease(
            ref.read(appControllerProvider).settings.powerSaver,
          ),
        );
      }
      if (Platform.isWindows) unawaited(_initWindowsDesktop(startMinimized));
    });
  }

  Future<void> _initWindowsDesktop(bool startMinimized) async {
    if (!Platform.isWindows) return;
    try {
      await windowManager.ensureInitialized();
      const options = WindowOptions(
        size: Size(1120, 780),
        minimumSize: Size(820, 600),
        center: true,
        title: 'Routa',
      );
      await windowManager.waitUntilReadyToShow(options, () async {
        if (!startMinimized) {
          await windowManager.show();
          await windowManager.focus();
        }
      });
      await windowManager.setPreventClose(true);
      windowManager.addListener(this);
      await trayManager.setIcon('assets/images/app_icon.ico');
      await trayManager.setToolTip('Routa');
      trayManager.addListener(this);
      _desktopReady = true;
      await _refreshTrayMenu();
      // Keep the Run key aligned with the current exe path and --minimized flag.
      if (ref.read(appControllerProvider).settings.launchAtStartup) {
        unawaited(WindowsStartup.apply(true));
      }
    } catch (_) {
      // Desktop-only plugins are unavailable in tests and on non-Windows hosts.
    }
  }

  String _trayTooltip(AppState s) {
    final status = switch (s.engineStatus) {
      EngineStatus.connected => L10n.current.connected_863545,
      EngineStatus.connecting => L10n.current.connecting_56d14c,
      EngineStatus.disconnecting => L10n.current.disconnecting_539b35,
      EngineStatus.error => L10n.current.error_f24e19,
      EngineStatus.disconnected => L10n.current.disconnected_2bdc29,
    };
    final node = s.activeNodeTag?.trim() ?? '';
    final raw = (s.engineStatus == EngineStatus.connected && node.isNotEmpty)
        ? 'Routa · $status · $node'
        : 'Routa · $status';
    // Windows NOTIFYICONDATA.szTip is capped at 128 UTF-16 code units.
    return raw.length > 120 ? '${raw.substring(0, 119)}…' : raw;
  }

  Future<void> _refreshTrayMenu() async {
    if (!Platform.isWindows || !_desktopReady) return;
    try {
      final s = ref.read(appControllerProvider);
      final connected = s.engineStatus == EngineStatus.connected;
      final busy =
          s.engineStatus == EngineStatus.connecting ||
          s.engineStatus == EngineStatus.disconnecting;
      final node = s.activeNodeTag?.trim() ?? '';
      final statusHeader = connected
          ? (node.isNotEmpty
                ? '${L10n.current.connected_863545} · $node'
                : L10n.current.connected_863545)
          : switch (s.engineStatus) {
              EngineStatus.connecting => L10n.current.connecting_765ae9,
              EngineStatus.disconnecting => L10n.current.disconnecting_ff2ad0,
              EngineStatus.error => L10n.current.connection_error_82d608,
              EngineStatus.disconnected => L10n.current.disconnected_2bdc29,
              EngineStatus.connected => L10n.current.connected_863545,
            };
      final mode = s.settings.proxyMode;
      final menu = Menu(
        items: [
          MenuItem(
            key: 'status',
            label: statusHeader.length > 48
                ? '${statusHeader.substring(0, 47)}…'
                : statusHeader,
            disabled: true,
          ),
          MenuItem.separator(),
          MenuItem(key: 'show', label: L10n.current.show_routa_3e4c96),
          MenuItem(
            key: 'toggle',
            label: connected
                ? L10n.current.disconnect_58cb3b
                : (busy ? L10n.current.working_dde1d8 : L10n.current.connect_5752f8),
            disabled: busy,
          ),
          MenuItem.separator(),
          MenuItem.checkbox(
            key: 'system_proxy',
            label: L10n.current.system_proxy_794ba6,
            checked: s.settings.systemProxy,
          ),
          MenuItem.submenu(
            key: 'mode_menu',
            label: L10n.current.proxy_mode_ecb611,
            submenu: Menu(
              items: [
                MenuItem.checkbox(
                  key: 'mode_rule',
                  label: L10n.current.auto_rule_5507cc,
                  checked: mode == ProxyMode.rule,
                ),
                MenuItem.checkbox(
                  key: 'mode_global',
                  label: L10n.current.global_5075eb,
                  checked: mode == ProxyMode.global,
                ),
                MenuItem.checkbox(
                  key: 'mode_direct',
                  label: L10n.current.direct_70d485,
                  checked: mode == ProxyMode.direct,
                ),
              ],
            ),
          ),
          MenuItem.separator(),
          MenuItem(key: 'exit', label: L10n.current.quit_routa_ea36e2),
        ],
      );
      await trayManager.setToolTip(_trayTooltip(s));
      await trayManager.setContextMenu(menu);
    } catch (_) {}
  }

  Future<void> _showMainWindow() async {
    try {
      if (await windowManager.isMinimized()) {
        await windowManager.restore();
      }
      await windowManager.show();
      await windowManager.focus();
      if (mounted) {
        ref.read(appControllerProvider.notifier).setForeground(true);
      }
    } catch (_) {}
  }

  Future<void> _quitApp() async {
    try {
      // Stop the core child process and restore system proxy before exiting.
      await ref.read(engineProvider).dispose();
    } catch (_) {}
    try {
      await trayManager.destroy();
    } catch (_) {}
    try {
      await windowManager.setPreventClose(false);
      await windowManager.destroy();
    } catch (_) {}
  }

  @override
  void onTrayIconMouseDown() {
    unawaited(_showMainWindow());
  }

  @override
  void onTrayIconRightMouseUp() {
    // tray_manager 0.9.2 leaves Windows ContextMenuTrigger at None, so open
    // the context menu explicitly on right-click release.
    unawaited(trayManager.popUpContextMenu());
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    final controller = ref.read(appControllerProvider.notifier);
    switch (menuItem.key) {
      case 'show':
        unawaited(_showMainWindow());
      case 'toggle':
        unawaited(controller.toggleConnection());
      case 'system_proxy':
        final s = ref.read(appControllerProvider).settings;
        controller.updateSettings(s.copyWith(systemProxy: !s.systemProxy));
      case 'mode_rule':
        controller.setProxyMode(ProxyMode.rule);
      case 'mode_global':
        controller.setProxyMode(ProxyMode.global);
      case 'mode_direct':
        controller.setProxyMode(ProxyMode.direct);
      case 'exit':
        unawaited(_quitApp());
    }
  }

  @override
  void onWindowClose() {
    final minimize = ref.read(appControllerProvider).settings.minimizeToTray;
    if (minimize) {
      if (mounted) {
        ref.read(appControllerProvider.notifier).setForeground(false);
      }
      unawaited(windowManager.hide());
    } else {
      unawaited(_quitApp());
    }
  }

  @override
  void onWindowMinimize() {
    if (mounted) {
      ref.read(appControllerProvider.notifier).setForeground(false);
    }
  }

  @override
  void onWindowRestore() {
    if (mounted) {
      ref.read(appControllerProvider.notifier).setForeground(true);
    }
  }

  @override
  void onWindowFocus() {
    if (mounted) {
      ref.read(appControllerProvider.notifier).setForeground(true);
    }
  }

  @override
  void onWindowEvent(String eventName) {
    if (!mounted) return;
    if (eventName == 'hide') {
      ref.read(appControllerProvider.notifier).setForeground(false);
    } else if (eventName == 'show') {
      ref.read(appControllerProvider.notifier).setForeground(true);
    }
  }

  @override
  void didHaveMemoryPressure() {
    final cache = PaintingBinding.instance.imageCache;
    cache.clear();
    cache.clearLiveImages();
    super.didHaveMemoryPressure();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_desktopReady && Platform.isWindows) {
      try {
        windowManager.removeListener(this);
        trayManager.removeListener(this);
      } catch (_) {}
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    final controller = ref.read(appControllerProvider.notifier);
    switch (state) {
      case AppLifecycleState.resumed:
        controller.setForeground(true);
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        // Immediately tear down telemetry sockets and timers to save battery.
        controller.setForeground(false);
      case AppLifecycleState.inactive:
        // Losing focus on desktop does not mean the window is hidden; keep monitoring.
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (Platform.isWindows) {
      ref.listen<EngineStatus>(
        appControllerProvider.select((s) => s.engineStatus),
        (_, _) => unawaited(_refreshTrayMenu()),
      );
      ref.listen<String>(
        appControllerProvider.select((s) => s.settings.language),
        (_, _) => unawaited(_refreshTrayMenu()),
      );
      ref.listen<ProxyMode>(
        appControllerProvider.select((s) => s.settings.proxyMode),
        (_, _) => unawaited(_refreshTrayMenu()),
      );
      ref.listen<bool>(
        appControllerProvider.select((s) => s.settings.systemProxy),
        (_, _) => unawaited(_refreshTrayMenu()),
      );
      ref.listen<String?>(
        appControllerProvider.select((s) => s.activeNodeTag),
        (_, _) => unawaited(_refreshTrayMenu()),
      );
    }
    final settings = ref.watch(appControllerProvider.select((s) => s.settings));
    final language = AppLanguage.fromCode(settings.language);
    L10n.setLanguage(language);
    final systemAccent = ref.watch(systemAccentProvider);
    final accent = settings.dynamicColor && systemAccent != null
        ? systemAccent
        : RoutaPalette.accentColor(settings.accent);
    final themeMode = switch (settings.themeMode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    final navigationObserver = ref.watch(appNavigationObserverProvider);
    return MaterialApp(
      title: 'Routa',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: RoutaTheme.light(accent),
      darkTheme: RoutaTheme.dark(accent),
      locale: language.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      navigatorObservers: [navigationObserver],
      home: const AppShell(),
    );
  }
}

/// Utility used across pages to label the current proxy mode.
String proxyModeLabel(ProxyMode mode, bool isZh) {
  switch (mode) {
    case ProxyMode.rule:
      return L10n.resolve(isZh).auto_214d40;
    case ProxyMode.global:
      return L10n.resolve(isZh).global_5075eb;
    case ProxyMode.direct:
      return L10n.resolve(isZh).direct_70d485;
  }
}
