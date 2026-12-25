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
      required AppSettings Function(AppSettings latest, String value) apply,
      String? Function(String value)? validate,
      bool allowEmpty = false,
    }) async {
      final value = await showSettingsTextPage(
        context: context,
        title: title,
        label: label,
        initial: current,
        hint: hint,
        validate: validate ??
            (v) => !allowEmpty && v.isEmpty
                ? context.l10n.cannot_be_empty_fedf41
                : null,
      );
      if (value == null || !context.mounted) return;
      final latest = ref.read(appControllerProvider).settings;
      updateSettings(ref, apply(latest, value.trim()));
    }

    final rows = <Widget>[
      SettingRow(
        icon: Icons.vpn_lock_outlined,
        title: 'Tailscale',
        subtitle: context.l10n.reach_tailnet_devices_accept_routes_d6abb6,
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
              ? context.l10n.not_set_switch_logs_level_to_info_to_94a1a1
              : maskSecret(settings.tailscaleAuthKey),
          onTap: () => editField(
            title: 'Tailscale Auth Key',
            label: context.l10n.auth_key_tskey_empty_to_clear_a8b84f,
            current: settings.tailscaleAuthKey,
            hint: 'tskey-auth-…',
            allowEmpty: true,
            apply: (latest, v) => latest.copyWith(tailscaleAuthKey: v),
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
              ? context.l10n.official_control_plane_default_adf6ed
              : settings.tailscaleControlUrl,
          monoSubtitle: true,
          onTap: () => editField(
            title: 'Tailscale Control URL',
            label: 'https://controlplane.tailscale.com',
            current: settings.tailscaleControlUrl,
            hint: 'https://controlplane.tailscale.com',
            allowEmpty: true,
            validate: (v) => validateHttpUrl(v, allowEmpty: true),
            apply: (latest, v) => latest.copyWith(tailscaleControlUrl: v),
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
              ? context.l10n.system_hostname_962464
              : settings.tailscaleHostname,
          monoSubtitle: true,
          onTap: () => editField(
            title: 'Tailscale Hostname',
            label: context.l10n.node_hostname_in_tailnet_c2a24f,
            current: settings.tailscaleHostname,
            hint: 'routa-phone',
            allowEmpty: true,
            apply: (latest, v) => latest.copyWith(tailscaleHostname: v),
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
              ? context.l10n.none_fa470b
              : settings.tailscaleExitNode,
          monoSubtitle: true,
          onTap: () => editField(
            title: 'Tailscale Exit Node',
            label: context.l10n.exit_node_name_or_ip_empty_to_disabl_51b829,
            current: settings.tailscaleExitNode,
            hint: 'exit-node-name',
            allowEmpty: true,
            apply: (latest, v) => latest.copyWith(tailscaleExitNode: v),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: p.textSecondary,
          ),
        ),
        SettingRow(
          icon: Icons.route_outlined,
          title: context.l10n.accept_routes_b1dc0f,
          subtitle: context.l10n.accept_subnet_routes_advertised_by_t_58c387,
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
      title: context.l10n.extended_network_tailscale_91df20,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          const SectionHeader(title: 'Tailscale'),
          SettingsGroup(children: rows),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              context.l10n.tailscale_is_compiled_into_the_core_0967c0,
              style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}
