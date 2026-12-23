// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tray_manager/legacy.dart';
import 'package:window_manager/legacy.dart';

import '../core/engine/engine_service.dart';
import '../core/models/app_settings.dart';
import 'l10n.dart';
import 'shell/app_shell.dart';
import 'state/app_controller.dart';
import 'theme/routa_theme.dart';

/// Android 12+ system accent color, resolved once at startup and overridden in
/// main() when available. Falls back to the brand accent when null.
final systemAccentProvider = Provider<Color?>((ref) => null);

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
      ref.read(appControllerProvider.notifier).setForeground(true);
      if (Platform.isWindows) unawaited(_initWindowsDesktop());
    });
  }

  Future<void> _initWindowsDesktop() async {
    if (!Platform.isWindows) return;
    try {
      await windowManager.ensureInitialized();
      const options = WindowOptions(
        size: Size(1120, 800),
        minimumSize: Size(880, 620),
        center: true,
        title: 'Routa',
      );
      await windowManager.waitUntilReadyToShow(options, () async {
        await windowManager.show();
        await windowManager.focus();
      });
      await windowManager.setPreventClose(true);
      windowManager.addListener(this);
      await trayManager.setIcon('assets/images/app_icon.ico');
      await trayManager.setToolTip('Routa');
      trayManager.addListener(this);
      _desktopReady = true;
      await _refreshTrayMenu();
    } catch (_) {
      // Desktop-only plugins are unavailable in tests and on non-Windows hosts.
    }
  }

  Future<void> _refreshTrayMenu() async {
    if (!Platform.isWindows || !_desktopReady) return;
    try {
      final s = ref.read(appControllerProvider);
      final connected = s.engineStatus == EngineStatus.connected;
      final busy = s.engineStatus == EngineStatus.connecting || s.engineStatus == EngineStatus.disconnecting;
      final menu = Menu(items: [
        MenuItem(key: 'show', label: tr('显示主窗口', 'Show Routa')),
        MenuItem.separator(),
        MenuItem(
          key: 'toggle',
          label: connected
              ? (tr('断开连接', 'Disconnect'))
              : (busy ? (tr('处理中…', 'Working…')) : (tr('连接', 'Connect'))),
          disabled: busy,
        ),
        MenuItem.separator(),
        MenuItem(key: 'exit', label: tr('退出 Routa', 'Quit Routa')),
      ]);
      await trayManager.setContextMenu(menu);
    } catch (_) {}
  }

  Future<void> _showMainWindow() async {
    try {
      await windowManager.show();
      await windowManager.focus();
    } catch (_) {}
  }

  Future<void> _quitApp() async {
    try {
      // Stop the core child process and restore system proxy before exiting.
      await ref.read(engineProvider).dispose();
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
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'show':
        unawaited(_showMainWindow());
      case 'toggle':
        unawaited(ref.read(appControllerProvider.notifier).toggleConnection());
      case 'exit':
        unawaited(_quitApp());
    }
  }

  @override
  void onWindowClose() {
    final minimize = ref.read(appControllerProvider).settings.minimizeToTray;
    if (minimize) {
      unawaited(windowManager.hide());
    } else {
      unawaited(_quitApp());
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
    return MaterialApp(
      title: 'Routa',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: RoutaTheme.light(accent),
      darkTheme: RoutaTheme.dark(accent),
      home: L10nScope(
        text: AppText(language),
        child: const AppShell(),
      ),
    );
  }
}

/// Utility used across pages to label the current proxy mode.
String proxyModeLabel(ProxyMode mode, bool isZh) {
  switch (mode) {
    case ProxyMode.rule:
      return trForBool(isZh, '自动', 'Auto');
    case ProxyMode.global:
      return trForBool(isZh, '全局', 'Global');
    case ProxyMode.direct:
      return trForBool(isZh, '直连', 'Direct');
  }
}
