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

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  String _perAppSummary(AppSettings s, bool isZh) {
    switch (s.perAppMode) {
      case 'exclude':
        return trArgs('绕过 {0} 个应用', '{0} bypassed', [s.perAppList.length]);
      case 'include':
        return trArgs('仅代理 {0} 个应用', '{0} proxied', [s.perAppList.length]);
      default:
        return tr('关闭', 'Off');
    }
  }

  String _dnsSummary(AppSettings s, bool isZh) {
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
      if (s.subAutoUpdate) tr('自动更新', 'Auto update'),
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final settings = state.settings;
    final isZh = context.isZh;
    final p = context.palette;
    final appVersion = ref.watch(
      updateControllerProvider.select((s) => s.currentVersion?.name),
    );
    final wide = MediaQuery.sizeOf(context).width >= 960;
    final hPad = wide ? 32.0 : 16.0;

    Future<void> push(Widget page) =>
        Navigator.of(context)
            .push<void>(MaterialPageRoute(builder: (_) => page));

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
              SectionHeader(title: tr('连接与网络', 'Connection & network')),
              SettingsGroup(
                children: [
                  if (Platform.isAndroid)
                    SettingNavRow(
                      icon: Icons.apps_rounded,
                      title: tr('分应用代理', 'Per-app proxy'),
                      value: _perAppSummary(settings, isZh),
                      onTap: () => push(const PerAppProxyPage()),
                    ),
                  SettingNavRow(
                    icon: Icons.dns_outlined,
                    title: 'DNS',
                    value: _dnsSummary(settings, isZh),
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
                      subtitle: tr(
                        'Always-on VPN、权限与系统选项',
                        'Always-on VPN, permissions and system options',
                      ),
                      onTap: () async {
                        final opened =
                            await AndroidVpnChannel.openVpnSettings();
                        if (!opened && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                tr(
                                  '无法打开系统 VPN 设置',
                                  'Unable to open system VPN settings',
                                ),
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
                ],
              ),
              const SizedBox(height: 22),
              SectionHeader(title: tr('界面与自动化', 'Interface & automation')),
              SettingsGroup(
                children: [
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
                ],
              ),
              const SizedBox(height: 22),
              SectionHeader(title: tr('数据与更新', 'Data & updates')),
              SettingsGroup(
                children: [
                  SettingNavRow(
                    icon: Icons.cloud_sync_outlined,
                    title: tr('备份与同步', 'Backup & sync'),
                    subtitle: tr(
                      'WebDAV · 局域网互传 · 自动快照 · 导入导出',
                      'WebDAV · LAN transfer · snapshots · import/export',
                    ),
                    onTap: () => push(const BackupSyncPage()),
                  ),
                  SettingNavRow(
                    icon: Icons.system_update_alt_rounded,
                    title: tr('更新与关于', 'Updates & about'),
                    value: 'v${appVersion ?? '1.0.0'}',
                    onTap: () => push(const UpdatesAboutPage()),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              SectionHeader(title: tr('高级', 'Advanced')),
              SettingsGroup(
                children: [
                  SettingNavRow(
                    icon: Icons.alt_route_rounded,
                    title: tr('分流与规则', 'Routing & rules'),
                    subtitle: tr(
                      '场景卡片、自定义规则、应用分流与规则集',
                      'Scenes, custom rules, per-app routing and rule-sets',
                    ),
                    value: trArgs('{0} 场景', '{0} scenes', [
                      state.scenes.length,
                    ]),
                    onTap: () => push(const RoutingPage()),
                  ),
                  SettingNavRow(
                    icon: Icons.memory_rounded,
                    title: tr('诊断与内核', 'Diagnostics & core'),
                    value: state.coreVersion ?? tr('缺失', 'Missing'),
                    valueColor: state.corePath == null ? p.danger : null,
                    onTap: () => push(const DiagnosticsPage()),
                  ),
                ],
              ),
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
}
