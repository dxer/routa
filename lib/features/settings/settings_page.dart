import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/l10n.dart';
import '../../app/state/app_controller.dart';
import '../../app/theme/routa_theme.dart';
import '../../app/widgets/routa_widgets.dart';
import '../../core/engine/android_vpn_channel.dart';
import '../../core/models/app_settings.dart';
import '../../core/update/update_controller.dart';
import '../backup/backup_sync_page.dart';
import '../routing/routing_page.dart';
import 'pages/advanced_connection_page.dart';
import 'pages/appearance_page.dart';
import 'pages/automation_page.dart';
import 'pages/diagnostics_page.dart';
import 'pages/dns_page.dart';
import 'pages/notifications_page.dart';
import 'pages/per_app_proxy_page.dart';
import 'pages/tailscale_page.dart';
import 'pages/updates_about_page.dart';

class _SettingsCategoryData {
  const _SettingsCategoryData({
    required this.icon,
    required this.title,
    required this.rows,
  });
  final IconData icon;
  final String title;
  final List<Widget> rows;
}

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  int _category = 0;

  String _perAppSummary(AppSettings s) {
    switch (s.perAppMode) {
      case 'exclude':
        return trArgs('绕过 {0} 个应用', '{0} bypassed', [s.perAppList.length]);
      case 'include':
        return trArgs('仅代理 {0} 个应用', '{0} proxied', [s.perAppList.length]);
      default:
        return tr('关闭', 'Off');
    }
  }

  String _dnsSummary(AppSettings s) {
    if (s.remoteDnsId == 'custom') return tr('自定义', 'Custom');
    for (final preset in DnsPresets.remote) {
      if (preset.id == s.remoteDnsId) {
        return tr(preset.labelZh, preset.labelEn);
      }
    }
    return tr('自动', 'Auto');
  }

  String _notificationsSummary(AppSettings s) {
    final parts = <String>[
      if (s.notifyShowSpeed) tr('实时速率', 'Speed'),
      if (s.notifyShowNode) tr('节点名称', 'Node'),
    ];
    return parts.isEmpty ? tr('关闭', 'Off') : parts.join(' · ');
  }

  String _appearanceSummary(AppSettings s) {
    final theme = switch (s.themeMode) {
      'light' => tr('浅色', 'Light'),
      'dark' => tr('深色', 'Dark'),
      _ => tr('跟随系统', 'System'),
    };
    final lang = s.language == 'zh'
        ? '中文'
        : AppLanguage.fromCode(s.language).nativeName;
    return '$theme · $lang';
  }

  String _automationSummary(AppSettings s) {
    final parts = <String>[
      if (s.autoConnect) tr('启动连接', 'Launch'),
      if (Platform.isAndroid && s.backgroundReleaseUi) tr('后台释放', 'Low memory'),
    ];
    return parts.isEmpty ? tr('关闭', 'Off') : parts.join(' · ');
  }

  String _tailscaleSummary(AppSettings s) {
    if (!s.tailscaleEnabled) return tr('关闭', 'Off');
    return s.tailscaleAuthKey.trim().isEmpty
        ? tr('待配置', 'Setup')
        : tr('已启用', 'On');
  }

  String _connectionSummary(AppSettings s) {
    if (Platform.isAndroid) return 'TUN · ${s.mixedPort}';
    return '${s.mixedPort} · ${s.tunEnabled ? 'TUN' : (tr('系统代理', 'System proxy'))}';
  }

  String _backupSummary(AppSettings s) =>
      s.webDavUrl.trim().isNotEmpty ? 'WebDAV' : tr('本地快照', 'Local');

  List<Widget> _connectionRows(
    BuildContext context,
    AppSettings settings,
    void Function(Widget) push,
  ) {
    final p = context.palette;
    return [
      if (Platform.isAndroid)
        SettingNavRow(
          icon: Icons.apps_rounded,
          title: tr('分应用代理', 'Per-app proxy'),
          value: _perAppSummary(settings),
          onTap: () => push(const PerAppProxyPage()),
        ),
      SettingNavRow(
        icon: Icons.dns_outlined,
        title: 'DNS',
        value: _dnsSummary(settings),
        onTap: () => push(const DnsPage()),
      ),
      SettingNavRow(
        icon: Icons.tune_rounded,
        title: tr('高级连接', 'Advanced connection'),
        value: _connectionSummary(settings),
        onTap: () => push(const AdvancedConnectionPage()),
      ),
      SettingNavRow(
        icon: Icons.vpn_lock_outlined,
        title: 'Tailscale',
        value: _tailscaleSummary(settings),
        onTap: () => push(const TailscalePage()),
      ),
      if (Platform.isAndroid)
        SettingRow(
          icon: Icons.vpn_key_outlined,
          title: tr('系统 VPN 设置', 'System VPN settings'),
          onTap: () async {
            final opened = await AndroidVpnChannel.openVpnSettings();
            if (!opened && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    tr('无法打开系统 VPN 设置', 'Unable to open system VPN settings'),
                  ),
                ),
              );
            }
          },
          trailing: Icon(
            Icons.open_in_new_rounded,
            size: 18,
            color: p.textSecondary,
          ),
        ),
    ];
  }

  List<Widget> _interfaceRows(
    WidgetRef ref,
    AppSettings settings,
    void Function(Widget) push,
  ) {
    return [
      SettingNavRow(
        icon: Icons.palette_outlined,
        title: tr('外观与语言', 'Appearance & language'),
        value: _appearanceSummary(settings),
        onTap: () => push(const AppearancePage()),
      ),
      if (Platform.isAndroid)
        SettingNavRow(
          icon: Icons.notifications_active_outlined,
          title: tr('通知与快捷方式', 'Notifications & shortcuts'),
          value: _notificationsSummary(settings),
          onTap: () => push(const NotificationsPage()),
        ),
      SettingNavRow(
        icon: Icons.bolt_rounded,
        title: tr('自动化', 'Automation'),
        value: _automationSummary(settings),
        onTap: () => push(const AutomationPage()),
      ),
    ];
  }

  List<Widget> _dataRows(
    BuildContext context,
    AppSettings settings,
    String? appVersion,
    String? availableVersion,
    void Function(Widget) push,
  ) {
    final p = context.palette;
    final hasUpdate = availableVersion != null && availableVersion.isNotEmpty;
    return [
      SettingNavRow(
        icon: Icons.cloud_sync_outlined,
        title: tr('备份与同步', 'Backup & sync'),
        value: _backupSummary(settings),
        onTap: () => push(const BackupSyncPage()),
      ),
      SettingNavRow(
        icon: Icons.system_update_alt_rounded,
        title: tr('更新与关于', 'Updates & about'),
        value: hasUpdate
            ? trArgs('有新版本 v{0}', 'New v{0}', [availableVersion])
            : 'v${appVersion ?? '1.0.0'}',
        valueColor: hasUpdate ? p.accent : null,
        onTap: () => push(const UpdatesAboutPage()),
      ),
    ];
  }

  List<Widget> _advancedRows(
    BuildContext context, {
    required int sceneCount,
    required String? coreVersion,
    required bool hasCorePath,
    required void Function(Widget) push,
  }) {
    final p = context.palette;
    return [
      SettingNavRow(
        icon: Icons.alt_route_rounded,
        title: tr('分流与规则', 'Routing & rules'),
        value: trArgs('{0} 场景', '{0} scenes', [sceneCount]),
        onTap: () => push(const RoutingPage()),
      ),
      SettingNavRow(
        icon: Icons.memory_rounded,
        title: tr('诊断与内核', 'Diagnostics & core'),
        value: coreVersion ?? tr('缺失', 'Missing'),
        monoValue: coreVersion != null,
        valueColor: !hasCorePath ? p.danger : null,
        onTap: () => push(const DiagnosticsPage()),
      ),
    ];
  }

  Widget _buildNarrow(
    BuildContext context, {
    required List<_SettingsCategoryData> categories,
    required double hPad,
  }) {
    final p = context.palette;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 36),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RoutaPageBar(title: tr('设置', 'Settings')),
              const SizedBox(height: 8),
              for (var i = 0; i < categories.length; i++) ...[
                if (i > 0) const SizedBox(height: 22),
                SectionHeader(title: categories[i].title),
                SettingsGroup(children: categories[i].rows),
              ],
              const SizedBox(height: 26),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.shield_outlined, size: 16, color: p.muted),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      tr(
                        '无遥测 · 配置仅保存在本机',
                        'No telemetry · Stored on your device',
                      ),
                      style: TextStyle(fontSize: 12.5, color: p.muted),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWide(
    BuildContext context, {
    required List<_SettingsCategoryData> categories,
    required double hPad,
  }) {
    final p = context.palette;
    final selected = _category.clamp(0, categories.length - 1);
    final active = categories[selected];
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RoutaPageBar(title: tr('设置', 'Settings')),
              const SizedBox(height: 8),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 280,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < categories.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _CategoryTile(
                                  icon: categories[i].icon,
                                  title: categories[i].title,
                                  selected: selected == i,
                                  onTap: () {
                                    if (selected == i) return;
                                    hapticSelect();
                                    setState(() => _category = i);
                                  },
                                ),
                              ),
                            const SizedBox(height: 16),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.shield_outlined,
                                    size: 16,
                                    color: p.muted,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      tr(
                                        '无遥测 · 配置仅保存在本机',
                                        'No telemetry · Stored on your device',
                                      ),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: p.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 28),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(4, 4, 4, 32),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 160),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeIn,
                          child: Column(
                            key: ValueKey(selected),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 4,
                                  bottom: 4,
                                ),
                                child: Text(
                                  active.title,
                                  style: context.texts.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              SettingsGroup(children: active.rows),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appControllerProvider.select((s) => s.settings));
    final sceneCount = ref.watch(
      appControllerProvider.select((s) => s.scenes.length),
    );
    final coreVersion = ref.watch(
      appControllerProvider.select((s) => s.coreVersion),
    );
    final hasCorePath = ref.watch(
      appControllerProvider.select((s) => s.corePath != null),
    );
    final appVersion = ref.watch(
      updateControllerProvider.select((s) => s.currentVersion?.name),
    );
    final availableVersion = ref.watch(
      updateControllerProvider.select((s) => s.available?.version),
    );

    void push(Widget page) {
      Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));
    }

    final categories = [
      _SettingsCategoryData(
        icon: Icons.palette_outlined,
        title: tr('界面与自动化', 'Interface & automation'),
        rows: _interfaceRows(ref, settings, push),
      ),
      _SettingsCategoryData(
        icon: Icons.wifi_tethering_rounded,
        title: tr('连接与网络', 'Connection & network'),
        rows: _connectionRows(context, settings, push),
      ),
      _SettingsCategoryData(
        icon: Icons.cloud_sync_outlined,
        title: tr('数据与更新', 'Data & updates'),
        rows: _dataRows(context, settings, appVersion, availableVersion, push),
      ),
      _SettingsCategoryData(
        icon: Icons.tune_rounded,
        title: tr('高级', 'Advanced'),
        rows: _advancedRows(
          context,
          sceneCount: sceneCount,
          coreVersion: coreVersion,
          hasCorePath: hasCorePath,
          push: push,
        ),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final hPad = wide ? 32.0 : 16.0;
        if (wide) {
          return _buildWide(context, categories: categories, hPad: hPad);
        }
        return _buildNarrow(context, categories: categories, hPad: hPad);
      },
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: selected ? p.accentSoft : p.surface,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: Icon(
                  icon,
                  size: 22,
                  color: selected ? p.accent : p.textSecondary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? p.accent : p.text,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
