import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/state/app_controller.dart';
import '../../../app/theme/routa_theme.dart';
import '../../../app/widgets/routa_widgets.dart';
import '../../../core/compiler/singbox_config_compiler.dart';
import '../../../core/models/app_settings.dart';
import '../../../core/utils/net_probe.dart';
import 'settings_common.dart';

class DnsPage extends ConsumerStatefulWidget {
  const DnsPage({super.key});

  @override
  ConsumerState<DnsPage> createState() => _DnsPageState();
}

class _DnsPageState extends ConsumerState<DnsPage> {
  bool _probing = false;

  String _presetLabel(List<DnsPreset> presets, String id, bool isZh) {
    for (final p in presets) {
      if (p.id == id) return p.label(isZh);
    }
    return presets.first.id;
  }

  Future<void> _editCustomDns({
    required bool remote,
    required AppSettings settings,
  }) async {
    final current = remote
        ? settings.remoteDnsCustom
        : settings.directDnsCustom;
    final value = await showSettingsTextPage(
      context: context,
      title: remote
          ? context.l10n.custom_remote_dns_463dd0
          : context.l10n.custom_direct_dns_1ae883,
      label: context.l10n.dns_url_https_tls_udp_ip_1fb4df,
      initial: current,
      hint: remote
          ? 'https://1.1.1.1/dns-query'
          : '223.5.5.5',
      validate: (v) {
        if (v.isEmpty) return context.l10n.enter_a_dns_address_28a100;
        if (!SingboxConfigCompiler.isValidCustomDns(v)) {
          return context.l10n.invalid_dns_use_https_tls_quic_udp_t_7af525;
        }
        return null;
      },
    );
    if (value == null || !mounted) return;
    final latest = ref.read(appControllerProvider).settings;
    final next = remote
        ? latest.copyWith(remoteDnsId: 'custom', remoteDnsCustom: value)
        : latest.copyWith(directDnsId: 'custom', directDnsCustom: value);
    updateSettings(ref, next);
  }

  Future<void> _testAndPickDns(AppSettings settings) async {
    if (_probing) return;
    setState(() => _probing = true);
    final isZh = context.isZh;
    try {
      Future<(String, DnsPreset, int)?> probe(List<DnsPreset> presets) async {
        final candidates = presets
            .where(
              (p) =>
                  p.id != 'custom' && p.host.isNotEmpty && p.host != 'system',
            )
            .toList();
        final results = await Future.wait(
          candidates.map((p) async {
            final ms = await NetProbe.tcpLatency(
              p.host,
              443,
              timeout: const Duration(seconds: 2),
            );
            return ms == null ? null : (p.id, p, ms);
          }),
        );
        final valid = results.whereType<(String, DnsPreset, int)>().toList()
          ..sort((a, b) => a.$3.compareTo(b.$3));
        return valid.isEmpty ? null : valid.first;
      }

      final remoteBest = await probe(DnsPresets.remote);
      final directBest = await probe(DnsPresets.direct);
      if (!mounted) return;
      if (remoteBest == null && directBest == null) {
        showSettingsSnack(
          context,
          context.l10n.dns_test_failed_no_preset_is_reachab_79e1bb,
        );
        return;
      }
      final latest = ref.read(appControllerProvider).settings;
      var next = latest;
      if (remoteBest != null && latest.remoteDnsId != 'custom') {
        next = next.copyWith(remoteDnsId: remoteBest.$1);
      }
      if (directBest != null && latest.directDnsId != 'custom') {
        next = next.copyWith(directDnsId: directBest.$1);
      }
      if (next.toJson().toString() != latest.toJson().toString()) {
        updateSettings(ref, next);
      }
      final parts = <String>[];
      if (remoteBest != null) {
        parts.add(
          context.l10n.remote_dns_arg0_arg1_ms_168532(l10nArg(remoteBest.$2.label(isZh)), l10nArg(remoteBest.$3)),
        );
      }
      if (directBest != null) {
        parts.add(
          context.l10n.direct_dns_arg0_arg1_ms_b4c4ea(l10nArg(directBest.$2.label(isZh)), l10nArg(directBest.$3)),
        );
      }
      if (mounted) showSettingsSnack(context, parts.join(' · '));
    } finally {
      if (mounted) setState(() => _probing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isZh = context.isZh;
    final settings = ref.watch(appControllerProvider.select((s) => s.settings));

    Widget presetSection({
      required String title,
      required List<DnsPreset> presets,
      required String selectedId,
      required String customValue,
      required void Function(String id) onSelect,
    }) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: title),
          SettingsGroup(
            children: [
              for (final preset in presets)
                RoutaChoiceRow(
                  title: preset.label(context.isZh),
                  subtitle: preset.id == 'custom'
                      ? (customValue.isEmpty
                            ? context.l10n.enter_a_custom_dns_server_96236a
                            : customValue)
                      : null,
                  selected: selectedId == preset.id,
                  onTap: () => onSelect(preset.id),
                ),
            ],
          ),
        ],
      );
    }

    return RoutaSubpageScaffold(
      title: 'DNS',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          presetSection(
            title: context.l10n.remote_dns_be9286,
            presets: DnsPresets.remote,
            selectedId: settings.remoteDnsId,
            customValue: settings.remoteDnsCustom,
            onSelect: (id) {
              if (id == 'custom') {
                _editCustomDns(remote: true, settings: settings);
              } else {
                updateSettings(ref, settings.copyWith(remoteDnsId: id));
              }
            },
          ),
          const SizedBox(height: 20),
          presetSection(
            title: context.l10n.direct_dns_0c3215,
            presets: DnsPresets.direct,
            selectedId: settings.directDnsId,
            customValue: settings.directDnsCustom,
            onSelect: (id) {
              if (id == 'custom') {
                _editCustomDns(remote: false, settings: settings);
              } else {
                updateSettings(ref, settings.copyWith(directDnsId: id));
              }
            },
          ),
          const SizedBox(height: 20),
          SectionHeader(title: context.l10n.dns_leak_protection_2a98fe),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.shield_rounded,
                title: context.l10n.strict_dns_9dbdef,
                subtitle: context.l10n.resolve_all_domains_through_remote_d_fce8f2,
                trailing: Switch(
                  value: settings.strictDns,
                  onChanged: (v) =>
                      updateSettings(ref, settings.copyWith(strictDns: v)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(title: context.l10n.auto_select_f70f0b),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.speed_rounded,
                title: context.l10n.test_auto_select_dns_71ab89,
                subtitle: context.l10n.measure_tcp_latency_of_presets_and_p_349224,
                onTap: _probing ? null : () => _testAndPickDns(settings),
                trailing: _probing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: p.textSecondary,
                      ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              context.l10n.remote_arg0_direct_arg1_1e82fd(l10nArg(_presetLabel(DnsPresets.remote, settings.remoteDnsId, isZh)), l10nArg(_presetLabel(DnsPresets.direct, settings.directDnsId, isZh))),
              style: TextStyle(fontSize: 12.5, color: p.muted),
            ),
          ),
        ],
      ),
    );
  }
}
