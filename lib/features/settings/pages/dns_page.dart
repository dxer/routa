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
      if (p.id == id) return tr(p.labelZh, p.labelEn);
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
          ? tr('自定义远程 DNS', 'Custom remote DNS')
          : tr('自定义直连 DNS', 'Custom direct DNS'),
      label: tr(
        'DNS 地址（https:// / tls:// / udp:// / 纯 IP）',
        'DNS URL (https:// / tls:// / udp:// / IP)',
      ),
      initial: current,
      hint: remote
          ? 'https://1.1.1.1/dns-query'
          : '223.5.5.5 或 udp://223.5.5.5',
      validate: (v) {
        if (v.isEmpty) return tr('请输入 DNS 地址', 'Enter a DNS address');
        if (!SingboxConfigCompiler.isValidCustomDns(v)) {
          return tr(
            '格式无效：使用 https:// / tls:// / quic:// / udp:// / tcp:// / 纯 IP（可带端口）或 system',
            'Invalid DNS: use https:// / tls:// / quic:// / udp:// / tcp:// / IP[:port] / system',
          );
        }
        return null;
      },
    );
    if (value == null || !mounted) return;
    final next = remote
        ? settings.copyWith(remoteDnsId: 'custom', remoteDnsCustom: value)
        : settings.copyWith(directDnsId: 'custom', directDnsCustom: value);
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
          tr('DNS 测速失败：预设服务器均不可达', 'DNS test failed: no preset is reachable'),
        );
        return;
      }
      var next = settings;
      if (remoteBest != null && settings.remoteDnsId != 'custom') {
        next = next.copyWith(remoteDnsId: remoteBest.$1);
      }
      if (directBest != null && settings.directDnsId != 'custom') {
        next = next.copyWith(directDnsId: directBest.$1);
      }
      if (next.toJson().toString() != settings.toJson().toString()) {
        updateSettings(ref, next);
      }
      final parts = <String>[];
      if (remoteBest != null) {
        parts.add(
          trArgs('远程 DNS：{0} {1} ms', 'Remote DNS: {0} {1} ms', [
            isZh ? remoteBest.$2.labelZh : remoteBest.$2.labelEn,
            remoteBest.$3,
          ]),
        );
      }
      if (directBest != null) {
        parts.add(
          trArgs('直连 DNS：{0} {1} ms', 'Direct DNS: {0} {1} ms', [
            isZh ? directBest.$2.labelZh : directBest.$2.labelEn,
            directBest.$3,
          ]),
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
                  title: tr(preset.labelZh, preset.labelEn),
                  subtitle: preset.id == 'custom'
                      ? (customValue.isEmpty
                            ? tr('输入自定义 DNS 服务器', 'Enter a custom DNS server')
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
            title: tr('远程 DNS', 'Remote DNS'),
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
            title: tr('直连 DNS', 'Direct DNS'),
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
          SectionHeader(title: tr('DNS 防泄露', 'DNS leak protection')),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.shield_rounded,
                title: tr('严格 DNS', 'Strict DNS'),
                subtitle: tr(
                  '所有域名均经远程 DNS 解析，不使用直连 DNS 解析 .cn / 国内域名',
                  'Resolve all domains through Remote DNS; do not use Direct DNS for .cn / China domains',
                ),
                trailing: Switch(
                  value: settings.strictDns,
                  onChanged: (v) =>
                      updateSettings(ref, settings.copyWith(strictDns: v)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(title: tr('自动选择', 'Auto select')),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.speed_rounded,
                title: tr('测速并自动选择', 'Test & auto-select DNS'),
                subtitle: tr(
                  '测量预设 DNS 的 TCP 延迟并选择最快；自定义配置保持不变',
                  'Measure TCP latency of presets and pick the fastest; custom DNS is kept',
                ),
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
              trArgs('当前远程：{0} · 直连：{1}', 'Remote: {0} · Direct: {1}', [
                _presetLabel(DnsPresets.remote, settings.remoteDnsId, isZh),
                _presetLabel(DnsPresets.direct, settings.directDnsId, isZh),
              ]),
              style: TextStyle(fontSize: 12.5, color: p.muted),
            ),
          ),
        ],
      ),
    );
  }
}
