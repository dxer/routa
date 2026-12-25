import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/state/app_controller.dart';
import '../../../app/theme/routa_theme.dart';
import '../../../app/widgets/dialogs.dart';
import '../../../app/widgets/routa_widgets.dart';
import '../../../core/engine/windows_native.dart';
import '../../../core/engine/windows_startup.dart';
import '../../../core/models/app_settings.dart';
import 'settings_common.dart';

class AdvancedConnectionPage extends ConsumerWidget {
  const AdvancedConnectionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appControllerProvider.select((s) => s.settings));
    final p = context.palette;

    void update(AppSettings next) => updateSettings(ref, next);

    Future<void> editTunMtu() async {
      final value = await showSettingsTextPage(
        context: context,
        title: 'TUN MTU',
        label: context.l10n.mtu_1280_9000_b842a0,
        initial: '${settings.tunMtu}',
        hint: '1500',
        keyboardType: TextInputType.number,
        helper: context.l10n.restarts_the_vpn_connection_when_cha_76cf87,
        validate: (v) {
          final parsed = int.tryParse(v);
          if (parsed == null || parsed < 1280 || parsed > 9000) {
            return context.l10n.mtu_range_1280_9000_badbb1;
          }
          return null;
        },
      );
      if (value == null || !context.mounted) return;
      final parsed = int.tryParse(value.trim());
      if (parsed != null) {
        update(ref.read(appControllerProvider).settings.copyWith(tunMtu: parsed));
      }
    }

    void openDelayUrls() {
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => const DelayTestUrlsPage(),
          settings: const RouteSettings(name: 'settings/delay-test-urls'),
        ),
      );
    }

    final rows = <Widget>[];
    if (Platform.isAndroid) {
      rows.addAll([
        SettingRow(
          icon: Icons.straighten_rounded,
          title: 'TUN MTU',
          subtitle: context.l10n.restarts_the_vpn_connection_when_cha_76cf87,
          onTap: editTunMtu,
          trailing: MonoValue('${settings.tunMtu}'),
        ),
        SettingRow(
          icon: Icons.gpp_maybe_outlined,
          title: context.l10n.strict_route_cd6e67,
          subtitle: '${context.l10n.prevent_apps_from_bypassing_the_vpn_46d686} · ${context.l10n.restarts_the_vpn_connection_when_cha_76cf87}',
          trailing: Switch(
            value: settings.tunStrictRoute,
            onChanged: (v) => update(settings.copyWith(tunStrictRoute: v)),
          ),
        ),
      ]);
    } else {
      final elevated = Platform.isWindows && WindowsNative.isElevated();
      Future<void> toggleWindowsTun(bool v) async {
        if (!Platform.isWindows || !v || elevated) {
          update(settings.copyWith(tunEnabled: v));
          return;
        }
        final confirm = await showConfirmDialog(
          context,
          title: context.l10n.administrator_required_a9aea5,
          message: context.l10n.tun_mode_on_windows_creates_a_virtua_a8d6f9,
          confirmLabel: context.l10n.restart_as_admin_ae9231,
        );
        if (!confirm || !context.mounted) return;
        update(settings.copyWith(tunEnabled: true));
        await ref.read(engineProvider).stop();
        // Ensure store.json finishes writing before spawning the elevated copy.
        await Future<void>.delayed(const Duration(milliseconds: 150));
        final ok = WindowsNative.relaunchElevated(arguments: '--relaunch');
        if (ok) {
          exit(0);
        } else if (context.mounted) {
          update(settings.copyWith(tunEnabled: false));
          showSettingsSnack(
            context,
            context.l10n.elevation_cancelled_tun_stays_off_8730ed,
          );
        }
      }

      rows.addAll([
        SettingRow(
          icon: Icons.settings_ethernet_rounded,
          title: context.l10n.system_proxy_794ba6,
          trailing: Switch(
            value: settings.systemProxy,
            onChanged: (v) => update(settings.copyWith(systemProxy: v)),
          ),
        ),
        SettingRow(
          icon: Icons.lan_outlined,
          title: context.l10n.tun_mode_04852f,
          subtitle: Platform.isWindows
              ? (elevated
                    ? context.l10n.running_elevated_bundled_wintun_56ed8c
                    : context.l10n.requires_admin_prompts_to_restart_62d618)
              : null,
          trailing: Switch(
            value: settings.tunEnabled,
            onChanged: toggleWindowsTun,
          ),
        ),
      ]);
      if (Platform.isWindows) {
        rows.addAll([
          SettingRow(
            icon: Icons.minimize_rounded,
            title: context.l10n.minimize_to_tray_on_close_6e2cdc,
            trailing: Switch(
              value: settings.minimizeToTray,
              onChanged: (v) => update(settings.copyWith(minimizeToTray: v)),
            ),
          ),
          SettingRow(
            icon: Icons.rocket_launch_outlined,
            title: context.l10n.launch_at_startup_23aa43,
            subtitle: context.l10n.start_minimized_in_tray_on_login_d4e718,
            trailing: Switch(
              value: settings.launchAtStartup,
              onChanged: (v) {
                update(settings.copyWith(launchAtStartup: v));
                WindowsStartup.apply(v);
              },
            ),
          ),
        ]);
      }
    }

    return RoutaSubpageScaffold(
      title: context.l10n.advanced_connection_1bc5cc,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionHeader(
            title: Platform.isAndroid ? 'VPN / TUN' : context.l10n.proxy_mode_ecb611,
          ),
          SettingsGroup(children: rows),
          const SizedBox(height: 20),
          SectionHeader(title: context.l10n.local_ports_core_4df8a0),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.device_hub_rounded,
                title: context.l10n.allow_lan_4f1432,
                subtitle: context.l10n.let_devices_on_your_lan_use_the_mixe_9c2552,
                trailing: Switch(
                  value: settings.allowLan,
                  onChanged: (v) => update(settings.copyWith(allowLan: v)),
                ),
              ),
              SettingRow(
                icon: Icons.swap_horiz_rounded,
                title: context.l10n.mixed_port_14ba2a,
                onTap: () => editNumberSetting(
                  context: context,
                  title: context.l10n.mixed_port_14ba2a,
                  current: settings.mixedPort,
                  min: 1024,
                  max: 65535,
                  mustDifferFrom: settings.clashApiPort,
                  onSaved: (v) => update(
                    ref.read(appControllerProvider).settings.copyWith(mixedPort: v),
                  ),
                ),
                trailing: MonoValue('${settings.mixedPort}'),
              ),
              SettingRow(
                icon: Icons.api_rounded,
                title: 'Clash API',
                onTap: () => editNumberSetting(
                  context: context,
                  title: 'Clash API',
                  current: settings.clashApiPort,
                  min: 1024,
                  max: 65535,
                  mustDifferFrom: settings.mixedPort,
                  onSaved: (v) => update(
                    ref.read(appControllerProvider).settings.copyWith(clashApiPort: v),
                  ),
                ),
                trailing: MonoValue('${settings.clashApiPort}'),
              ),
              SettingRow(
                icon: Icons.travel_explore_rounded,
                title: 'FakeIP',
                trailing: Switch(
                  value: settings.fakeIp,
                  onChanged: (v) => update(settings.copyWith(fakeIp: v)),
                ),
              ),
              SettingRow(
                icon: Icons.language_rounded,
                title: 'IPv6',
                trailing: Switch(
                  value: settings.ipv6,
                  onChanged: (v) => update(settings.copyWith(ipv6: v)),
                ),
              ),
              SettingRow(
                icon: Icons.dataset_outlined,
                title: context.l10n.rule_sets_srs_4698e1,
                subtitle: context.l10n.enable_binary_rule_set_matching_15e6b3,
                trailing: Switch(
                  value: settings.useRuleSets,
                  onChanged: (v) => update(settings.copyWith(useRuleSets: v)),
                ),
              ),
              SettingRow(
                icon: Icons.speed_rounded,
                title: context.l10n.test_urls_666aa2,
                subtitle: settings.delayTestUrl,
                monoSubtitle: true,
                onTap: openDelayUrls,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${settings.delayTestUrls.length}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: p.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: p.textSecondary,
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


class DelayTestUrlsPage extends ConsumerWidget {
  const DelayTestUrlsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final settings = ref.watch(appControllerProvider.select((s) => s.settings));
    final urls = settings.delayTestUrls.contains(settings.delayTestUrl)
        ? settings.delayTestUrls
        : <String>[settings.delayTestUrl, ...settings.delayTestUrls];
    final selected = settings.delayTestUrl;

    void selectUrl(String url) {
      if (url == selected) return;
      hapticSelect();
      updateSettings(ref, settings.copyWith(delayTestUrl: url));
    }

    Future<void> addUrl() async {
      final value = await showSettingsTextPage(
        context: context,
        title: context.l10n.add_test_url_116771,
        label: 'URL',
        initial: '',
        hint: defaultDelayTestUrl,
        keyboardType: TextInputType.url,
        validate: (v) => validateHttpUrl(v),
      );
      if (value == null || !context.mounted) return;
      final url = value.trim();
      final latest = ref.read(appControllerProvider).settings;
      final latestUrls = latest.delayTestUrls.contains(latest.delayTestUrl)
          ? latest.delayTestUrls
          : <String>[latest.delayTestUrl, ...latest.delayTestUrls];
      final exists = latestUrls.contains(url);
      final next = List<String>.of(latestUrls);
      if (!exists) next.add(url);
      updateSettings(
        ref,
        latest.copyWith(delayTestUrls: next, delayTestUrl: url),
      );
      if (context.mounted) {
        showSettingsSnack(
          context,
          exists
              ? context.l10n.switched_to_this_test_url_ae5b48
              : context.l10n.test_url_added_and_selected_99c8ff,
        );
      }
    }

    void deleteUrl(String url) {
      if (urls.length <= 1) return;
      final next = List<String>.of(urls)..remove(url);
      final nextSelected = selected == url ? next.first : selected;
      updateSettings(
        ref,
        settings.copyWith(delayTestUrls: next, delayTestUrl: nextSelected),
      );
      showSettingsSnack(context, context.l10n.test_url_removed_1e5db9);
    }

    return RoutaSubpageScaffold(
      title: context.l10n.latency_test_urls_585712,
      actions: [
        IconButton(
          tooltip: context.l10n.add_url_0f7933,
          onPressed: addUrl,
          icon: Icon(Icons.add_rounded, size: 23, color: p.accent),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionHeader(
            title: context.l10n.test_urls_666aa2,
            subtitle: context.l10n.choose_one_for_latency_tests_b35245,
          ),
          SettingsGroup(
            children: [
              for (final url in urls)
                _DelayUrlRow(
                  url: url,
                  selected: url == selected,
                  canDelete: urls.length > 1,
                  onSelect: () => selectUrl(url),
                  onDelete: () => deleteUrl(url),
                ),
            ],
          ),
          const SizedBox(height: 12),
          RoutaButton(
            label: context.l10n.add_test_url_116771,
            icon: Icons.add_rounded,
            variant: RoutaButtonVariant.tonal,
            expand: true,
            onPressed: addUrl,
          ),
          const SizedBox(height: 14),
          Text(
            context.l10n.http_204_urls_need_fewer_handshakes_c0a9cd,
            style: TextStyle(
              fontSize: 12.5,
              color: p.muted,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _DelayUrlRow extends StatelessWidget {
  const _DelayUrlRow({
    required this.url,
    required this.selected,
    required this.canDelete,
    required this.onSelect,
    required this.onDelete,
  });

  final String url;
  final bool selected;
  final bool canDelete;
  final VoidCallback onSelect;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
              onTap: onSelect,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 8, 8),
                child: Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 22,
                      color: selected ? p.accent : p.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            url,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: RoutaTheme.monoFont,
                              fontSize: 12.5,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: p.text,
                            ),
                          ),
                          if (selected) ...[
                            const SizedBox(height: 2),
                            Text(
                              context.l10n.currently_used_29b40f,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: p.accent,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (canDelete)
            IconButton(
              tooltip: context.l10n.delete_7a8c3e,
              onPressed: onDelete,
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 19,
                color: p.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}
