import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/theme/routa_theme.dart';
import '../../../app/widgets/routa_widgets.dart';

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = [
      (
        Icons.shield_outlined,
        tr('无账号 · 无遥测 · 无广告', 'No account · No telemetry · No ads'),
        tr(
          'Routa 不收集使用统计、设备标识或行为数据，也不包含第三方分析或广告 SDK。',
          'Routa collects no usage analytics, device identifiers or behavioral data, and contains no third-party analytics or ad SDKs.',
        ),
      ),
      (
        Icons.storage_outlined,
        tr('配置与数据仅保存在本机', 'Your data stays on your device'),
        tr(
          '订阅、节点、规则、快照与日志保存在本机。卸载应用或清除数据后即被删除；WebDAV 密码与 Tailscale Auth Key 会从备份中剔除。',
          'Subscriptions, nodes, rules, snapshots and logs live on this device and are removed when you clear app data or uninstall. WebDAV passwords and Tailscale auth keys are stripped from backups.',
        ),
      ),
      (
        Icons.cloud_done_outlined,
        tr('仅在你主动操作时联网', 'Only connects when you ask'),
        tr(
          '订阅与规则集下载、应用更新源、WebDAV 同步、局域网互传、出口 IP 检测（ip-api.com）、DNS 测速、代理节点与 Tailscale 控制面。Routa 没有自有后端服务器。',
          'Subscription and rule-set downloads, your update feed, WebDAV sync, same-LAN transfer, exit IP lookup (ip-api.com), DNS tests, proxy nodes and the Tailscale control plane. Routa has no server backend of its own.',
        ),
      ),
      (
        Icons.perm_data_setting_outlined,
        tr('权限只用于对应功能', 'Permissions serve specific features'),
        tr(
          'VPN 用于承载代理；通知用于显示连接状态与速率；相机仅用于扫码；已安装应用列表用于分应用代理与应用分流（图标按需读取、不上传）；安装权限用于应用内更新。',
          'VPN for tunneling; notifications for connection state and speed; camera only for QR scanning; installed-app list for per-app proxy and app routing (icons are loaded on demand and never uploaded); install permission for in-app updates.',
        ),
      ),
      (
        Icons.description_outlined,
        tr('完整说明', 'Full policy'),
        tr(
          '完整隐私说明见项目根目录 PRIVACY.md，会随版本同步更新。',
          'The complete policy lives in PRIVACY.md at the repository root and is updated with releases.',
        ),
      ),
    ];
    return RoutaSubpageScaffold(
      title: tr('隐私说明', 'Privacy'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          RoutaCard(
            padding: const EdgeInsets.all(20),
            color: Color.alphaBlend(
              p.accent.withValues(alpha: p.isDark ? 0.16 : 0.07),
              p.surface,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: p.accentSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.lock_outline_rounded, color: p.accent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    tr(
                      '本地优先，默认不发送任何使用数据。',
                      'Local-first. No usage data is sent by default.',
                    ),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SettingsGroup(
            children: [
              for (final item in items)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: p.surfaceAlt,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(item.$1, size: 19, color: p.textSecondary),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.$2,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: p.text,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.$3,
                              style: TextStyle(
                                fontSize: 13,
                                color: p.textSecondary,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
