import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/state/app_controller.dart';
import '../../../app/theme/routa_theme.dart';
import '../../../app/widgets/routa_widgets.dart';
import '../../../core/models/app_settings.dart';
import 'settings_common.dart';

class TailscalePage extends ConsumerWidget {
  const TailscalePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appControllerProvider.select((s) => s.settings));
    final p = context.palette;

    Future<void> editField({
      required String title,
      required String label,
      required String current,
      required String? hint,
      required AppSettings Function(String value) apply,
      bool allowEmpty = false,
    }) async {
      final value = await showSettingsTextPage(
        context: context,
        title: title,
        label: label,
        initial: current,
        hint: hint,
        validate: (v) =>
            !allowEmpty && v.isEmpty ? tr('不能为空', 'Cannot be empty') : null,
      );
      if (value == null || !context.mounted) return;
      final next = apply(value.trim());
      updateSettings(ref, next);
    }

    final rows = <Widget>[
      SettingRow(
        icon: Icons.vpn_lock_outlined,
        title: 'Tailscale',
        subtitle: tr(
          '连接尾网设备 / 接受子网路由 / 使用 Exit Node',
          'Reach tailnet devices, accept routes, use an exit node',
        ),
        trailing: Switch(
          value: settings.tailscaleEnabled,
          onChanged: (v) =>
              updateSettings(ref, settings.copyWith(tailscaleEnabled: v)),
        ),
      ),
      if (settings.tailscaleEnabled) ...[
        SettingRow(
          icon: Icons.key_outlined,
          title: 'Auth Key',
          subtitle: settings.tailscaleAuthKey.isEmpty
              ? tr(
                  '未设置（首次连接需切换日志级别为 Info 查看登录链接）',
                  'Not set (switch Logs level to Info to see the login URL)',
                )
              : maskSecret(settings.tailscaleAuthKey),
          onTap: () => editField(
            title: 'Tailscale Auth Key',
            label: tr(
              'Auth Key（tskey-…，留空清除）',
              'Auth Key (tskey-…, empty to clear)',
            ),
            current: settings.tailscaleAuthKey,
            hint: 'tskey-auth-…',
            allowEmpty: true,
            apply: (v) => settings.copyWith(tailscaleAuthKey: v),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: p.textSecondary,
          ),
        ),
        SettingRow(
          icon: Icons.cloud_outlined,
          title: 'Control URL',
          subtitle: settings.tailscaleControlUrl.isEmpty
              ? tr('默认官方控制面', 'Official control plane (default)')
              : settings.tailscaleControlUrl,
          monoSubtitle: true,
          onTap: () => editField(
            title: 'Tailscale Control URL',
            label: 'https://controlplane.tailscale.com',
            current: settings.tailscaleControlUrl,
            hint: 'https://controlplane.tailscale.com',
            allowEmpty: true,
            apply: (v) => settings.copyWith(tailscaleControlUrl: v),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: p.textSecondary,
          ),
        ),
        SettingRow(
          icon: Icons.dns_outlined,
          title: 'Hostname',
          subtitle: settings.tailscaleHostname.isEmpty
              ? tr('默认设备名', 'System hostname')
              : settings.tailscaleHostname,
          monoSubtitle: true,
          onTap: () => editField(
            title: 'Tailscale Hostname',
            label: tr('此设备在尾网中的名称', 'Node hostname in tailnet'),
            current: settings.tailscaleHostname,
            hint: 'routa-phone',
            allowEmpty: true,
            apply: (v) => settings.copyWith(tailscaleHostname: v),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: p.textSecondary,
          ),
        ),
        SettingRow(
          icon: Icons.exit_to_app_rounded,
          title: 'Exit Node',
          subtitle: settings.tailscaleExitNode.isEmpty
              ? tr('不使用', 'None')
              : settings.tailscaleExitNode,
          monoSubtitle: true,
          onTap: () => editField(
            title: 'Tailscale Exit Node',
            label: tr(
              'Exit Node 名称或 IP（留空关闭）',
              'Exit node name or IP (empty to disable)',
            ),
            current: settings.tailscaleExitNode,
            hint: 'exit-node-name',
            allowEmpty: true,
            apply: (v) => settings.copyWith(tailscaleExitNode: v),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: p.textSecondary,
          ),
        ),
        SettingRow(
          icon: Icons.route_outlined,
          title: tr('接受子网路由', 'Accept routes'),
          subtitle: tr(
            '接受尾网其他节点广播的子网路由',
            'Accept subnet routes advertised by tailnet peers',
          ),
          trailing: Switch(
            value: settings.tailscaleAcceptRoutes,
            onChanged: (v) => updateSettings(
              ref,
              settings.copyWith(tailscaleAcceptRoutes: v),
            ),
          ),
        ),
      ],
    ];

    return RoutaSubpageScaffold(
      title: tr('扩展网络 · Tailscale', 'Extended network · Tailscale'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          const SectionHeader(title: 'Tailscale'),
          SettingsGroup(children: rows),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              tr(
                'Tailscale 由订阅配置编译为内核出站，修改后重新连接生效。',
                'Tailscale is compiled into the core outbound; reconnect to apply changes.',
              ),
              style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}
