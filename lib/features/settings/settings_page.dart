import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/l10n.dart';
import '../../app/state/app_controller.dart';
import '../../app/theme/routa_theme.dart';
import '../../app/widgets/dialogs.dart';
import '../../app/widgets/routa_widgets.dart';
import '../../core/compiler/singbox_config_compiler.dart';
import '../../core/engine/android_vpn_channel.dart';
import '../../core/engine/windows_startup.dart';
import '../../core/models/app_settings.dart';
import '../../core/update/update_controller.dart';
import '../../core/utils/local_dialog.dart';
import '../../core/utils/net_probe.dart';
import '../../app/widgets/network_check_dialog.dart';
import '../backup/backup_sync_page.dart';
import '../../app/widgets/update_dialog.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _validating = false;
  bool _probingDns = false;

  Future<void> _testAndPickDns(AppSettings settings) async {
    if (_probingDns) return;
    setState(() => _probingDns = true);
    final isZh = context.isZh;
    try {
      Future<(String, DnsPreset, int)?> probe(
        List<DnsPreset> presets,
        String? skipId,
      ) async {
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

      final remoteBest = await probe(DnsPresets.remote, null);
      final directBest = await probe(DnsPresets.direct, null);
      if (remoteBest == null && directBest == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                tr(
                  'DNS 测速失败：预设服务器均不可达',
                  'DNS test failed: no preset is reachable',
                ),
              ),
            ),
          );
        }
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
        _update(next);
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
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(parts.join(' · '))));
      }
    } finally {
      if (mounted) setState(() => _probingDns = false);
    }
  }

  Future<void> _exportDiagnostics() async {
    final isZh = context.isZh;
    final report = ref
        .read(appControllerProvider.notifier)
        .buildDiagnosticsReport();
    final stamp = DateTime.now().toIso8601String().replaceAll(
      RegExp(r'[:.]'),
      '-',
    );
    try {
      final saved = await LocalDialog.saveTextFile(
        suggestedName: 'routa-diagnostics-$stamp.txt',
        content: report,
        title: isZh ? '导出诊断日志' : 'Export diagnostic logs',
      );
      if (saved != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('已导出诊断日志', 'Diagnostic logs exported'))),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(trArgs('导出失败：{0}', 'Export failed: {0}', [e]))),
      );
    }
  }

  Future<void> _editNumber({
    required String title,
    required int current,
    required int min,
    required int max,
    required ValueChanged<int> onSaved,
    int? mustDifferFrom,
  }) async {
    final value = await showTextPromptDialog(
      context,
      title: title,
      label: trArgs('端口 ({0}–{1})', 'Port ({0}–{1})', [min, max]),
      initial: '$current',
      confirmLabel: tr('保存', 'Save'),
    );
    if (value == null) return;
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed < min || parsed > max) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(trArgs('端口范围 {0}–{1}', 'Range: {0}–{1}', [min, max])),
        ),
      );
      return;
    }
    if (mustDifferFrom != null && parsed == mustDifferFrom) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('不能与另一个端口相同', 'Ports must be different'))),
      );
      return;
    }
    onSaved(parsed);
  }

  Future<void> _editDelayUrl(AppSettings settings) async {
    final value = await showTextPromptDialog(
      context,
      title: tr('测速地址', 'Latency URL'),
      label: 'URL',
      initial: settings.delayTestUrl,
      hint: 'https://www.gstatic.com/generate_204',
      confirmLabel: tr('保存', 'Save'),
    );
    if (value == null) return;
    final url = value.trim();
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('请输入 http(s) 地址', 'Enter an http(s) URL'))),
      );
      return;
    }
    _update(settings.copyWith(delayTestUrl: url));
  }

  Future<void> _editUpdateFeed(AppSettings settings) async {
    final value = await showTextPromptDialog(
      context,
      title: tr('更新源地址', 'Update feed URL'),
      label: tr(
        'GitHub Releases API 或 JSON 清单（留空禁用）',
        'GitHub Releases API or manifest JSON (empty to disable)',
      ),
      initial: settings.updateFeedUrl,
      hint: 'https://api.github.com/repos/<owner>/<repo>/releases/latest',
      confirmLabel: tr('保存', 'Save'),
    );
    if (value == null) return;
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) {
      final uri = Uri.tryParse(trimmed);
      if (uri == null ||
          !(uri.scheme == 'http' || uri.scheme == 'https') ||
          uri.host.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('请输入有效的 http(s) 地址', 'Enter a valid http(s) URL')),
          ),
        );
        return;
      }
    }
    _update(settings.copyWith(updateFeedUrl: trimmed));
  }

  Future<void> _checkUpdate() async {
    final controller = ref.read(updateControllerProvider.notifier);
    await controller.checkManually();
    if (!mounted) return;
    final state = ref.read(updateControllerProvider);
    final isZh = context.isZh;
    if (state.available != null) {
      await showUpdateDialog(context);
      return;
    }
    final message = state.checkError != null
        ? localizeUpdateError(state.checkError!, isZh)
        : (tr('已是最新版本', 'You are up to date'));
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _editTunMtu(AppSettings settings) async {
    final value = await showTextPromptDialog(
      context,
      title: 'TUN MTU',
      label: tr('MTU（1280–9000）', 'MTU (1280–9000)'),
      initial: '${settings.tunMtu}',
      hint: '1500',
      confirmLabel: tr('保存', 'Save'),
    );
    if (value == null) return;
    final parsed = int.tryParse(value.trim());
    if (parsed == null || parsed < 1280 || parsed > 9000) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('MTU 范围 1280–9000', 'MTU range: 1280–9000'))),
      );
      return;
    }
    _update(settings.copyWith(tunMtu: parsed));
  }

  Future<void> _editCustomDns({
    required bool remote,
    required AppSettings settings,
  }) async {
    final current = remote
        ? settings.remoteDnsCustom
        : settings.directDnsCustom;
    final value = await showTextPromptDialog(
      context,
      title: remote
          ? (tr('自定义远程 DNS', 'Custom remote DNS'))
          : (tr('自定义直连 DNS', 'Custom direct DNS')),
      label: tr(
        'DNS 地址（https:// / tls:// / udp:// / 纯 IP）',
        'DNS URL (https:// / tls:// / udp:// / IP)',
      ),
      initial: current,
      hint: remote
          ? 'https://1.1.1.1/dns-query'
          : '223.5.5.5 或 udp://223.5.5.5',
      confirmLabel: tr('保存', 'Save'),
    );
    if (value == null) return;
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('请输入 DNS 地址', 'Enter a DNS address'))),
      );
      return;
    }
    if (!SingboxConfigCompiler.isValidCustomDns(trimmed)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'DNS 格式无效，请输入 https:// / tls:// / quic:// / udp:// / tcp:// / 纯 IP（可带端口）或 system',
              'Invalid DNS. Use https:// / tls:// / quic:// / udp:// / tcp:// / IP[:port] / system',
            ),
          ),
        ),
      );
      return;
    }
    if (remote) {
      _update(
        settings.copyWith(remoteDnsId: 'custom', remoteDnsCustom: trimmed),
      );
    } else {
      _update(
        settings.copyWith(directDnsId: 'custom', directDnsCustom: trimmed),
      );
    }
  }

  Future<void> _editTailscaleField({
    required AppSettings settings,
    required String title,
    required String label,
    required String current,
    required String? hint,
    required AppSettings Function(String value) apply,
    bool allowEmpty = false,
  }) async {
    final value = await showTextPromptDialog(
      context,
      title: title,
      label: label,
      initial: current,
      hint: hint,
      confirmLabel: tr('保存', 'Save'),
    );
    if (value == null) return;
    final trimmed = value.trim();
    if (!allowEmpty && trimmed.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(tr('不能为空', 'Cannot be empty'))));
      return;
    }
    _update(apply(trimmed));
  }

  void _update(AppSettings next) {
    ref.read(appControllerProvider.notifier).updateSettings(next);
  }

  Future<void> _validateConfig() async {
    if (_validating) return;
    setState(() => _validating = true);
    final outcome = await ref
        .read(appControllerProvider.notifier)
        .validateConfig();
    if (!mounted) return;
    setState(() => _validating = false);
    await _showValidationDialog(context, outcome);
  }

  Future<void> _pickAndroidApps(AppSettings settings) async {
    final apps = await AndroidVpnChannel.getInstalledApps();
    if (!mounted) return;
    final selected = await showDialog<List<String>>(
      context: context,
      builder: (_) => _AndroidAppPickerDialog(
        apps: apps,
        initialSelected: settings.perAppList,
      ),
    );
    if (selected != null && mounted) {
      _update(settings.copyWith(perAppList: selected));
    }
  }

  Future<void> _exportBackup() async {
    final ctrl = ref.read(appControllerProvider.notifier);
    final content = ctrl.buildBackupJson();
    try {
      final saved = await LocalDialog.saveTextFile(
        suggestedName: 'routa-backup.json',
        content: content,
        title: tr('导出备份', 'Export backup'),
      );
      if (saved != null && mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(tr('已导出备份', 'Backup exported'))));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(trArgs('导出失败：{0}', 'Export failed: {0}', [e]))),
      );
    }
  }

  Future<void> _importBackup() async {
    if (!LocalDialog.supportsFilePicker) {
      await _showPasteBackupSheet(context);
      return;
    }
    final text = await LocalDialog.pickTextFileContent(
      title: tr('选择备份文件', 'Select backup'),
    );
    if (!mounted || text == null) return;
    if (text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('文件内容为空', 'The selected file is empty'))),
      );
      return;
    }
    final ok = await showConfirmDialog(
      context,
      title: tr('恢复备份？', 'Restore backup?'),
      message: tr('当前配置将被覆盖。', 'Current configuration will be replaced.'),
      confirmLabel: tr('恢复', 'Restore'),
      danger: true,
    );
    if (ok) {
      await ref.read(appControllerProvider.notifier).importBackup(text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final settings = state.settings;
    final p = context.palette;
    final isZh = context.isZh;
    final wide = MediaQuery.sizeOf(context).width >= 960;
    final updateChecking = ref.watch(
      updateControllerProvider.select((s) => s.checking),
    );
    final appVersionName = ref.watch(
      updateControllerProvider.select((s) => s.currentVersion?.name),
    );
    final offeredVersion = ref.watch(
      updateControllerProvider.select((s) => s.available?.version),
    );
    final hPad = wide ? 32.0 : 16.0;

    final appearance = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: tr('外观', 'Appearance')),
        SettingsGroup(
          children: [
            SettingRow(
              icon: Icons.brightness_6_outlined,
              title: tr('主题', 'Theme'),
              bottom: _Segmented<String>(
                expand: true,
                value: settings.themeMode,
                options: [
                  ('system', tr('跟随系统', 'System')),
                  ('light', tr('浅色', 'Light')),
                  ('dark', tr('深色', 'Dark')),
                ],
                onChanged: (v) => _update(settings.copyWith(themeMode: v)),
              ),
            ),
            SettingRow(
              icon: Icons.palette_outlined,
              title: tr('强调色', 'Accent'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final option in RoutaPalette.accentOptions)
                    Tooltip(
                      message: tr(option.labelZh, option.labelEn),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () =>
                            _update(settings.copyWith(accent: option.key)),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: option.color,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: settings.accent == option.key
                                    ? p.text
                                    : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: settings.accent == option.key
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 14,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SettingRow(
              icon: Icons.translate_rounded,
              title: tr('语言', 'Language'),
              trailing: _Segmented<String>(
                value: settings.language,
                options: [
                  for (final language in AppLanguage.values)
                    (
                      language.code,
                      language.code == 'zh' ? '中文' : language.nativeName,
                    ),
                ],
                onChanged: (v) => controller.setLanguage(v),
              ),
            ),
          ],
        ),
      ],
    );

    final network = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: tr('网络', 'Network')),
        SettingsGroup(
          children: [
            if (!Platform.isAndroid)
              SettingRow(
                icon: Icons.settings_ethernet_rounded,
                title: tr('系统代理', 'System proxy'),
                trailing: Switch(
                  value: settings.systemProxy,
                  onChanged: (v) => _update(settings.copyWith(systemProxy: v)),
                ),
              ),
            if (!Platform.isAndroid)
              SettingRow(
                icon: Icons.lan_outlined,
                title: tr('TUN 模式', 'TUN mode'),
                trailing: Switch(
                  value: settings.tunEnabled,
                  onChanged: (v) => _update(settings.copyWith(tunEnabled: v)),
                ),
              ),
            if (Platform.isWindows) ...[
              SettingRow(
                icon: Icons.minimize_rounded,
                title: tr('关闭时最小化到托盘', 'Minimize to tray on close'),
                trailing: Switch(
                  value: settings.minimizeToTray,
                  onChanged: (v) =>
                      _update(settings.copyWith(minimizeToTray: v)),
                ),
              ),
              SettingRow(
                icon: Icons.rocket_launch_outlined,
                title: tr('开机自启', 'Launch at startup'),
                trailing: Switch(
                  value: settings.launchAtStartup,
                  onChanged: (v) {
                    _update(settings.copyWith(launchAtStartup: v));
                    WindowsStartup.apply(v);
                  },
                ),
              ),
            ],
            if (Platform.isAndroid) ...[
              SettingRow(
                icon: Icons.apps_rounded,
                title: tr('分应用代理', 'Per-app proxy'),
                trailing: _MenuValue(
                  label: switch (settings.perAppMode) {
                    'exclude' => trArgs('黑名单 ({0})', 'Bypass ({0})', [
                      settings.perAppList.length,
                    ]),
                    'include' => trArgs('白名单 ({0})', 'Only ({0})', [
                      settings.perAppList.length,
                    ]),
                    _ => tr('关闭', 'Off'),
                  },
                  items: [
                    PopupMenuItem(value: 'off', child: Text(tr('关闭', 'Off'))),
                    PopupMenuItem(
                      value: 'exclude',
                      child: Text(tr('黑名单（绕过所选）', 'Bypass selected')),
                    ),
                    PopupMenuItem(
                      value: 'include',
                      child: Text(tr('白名单（仅代理所选）', 'Proxy selected only')),
                    ),
                  ],
                  onSelected: (mode) =>
                      _update(settings.copyWith(perAppMode: mode)),
                ),
              ),
              if (settings.perAppMode != 'off')
                SettingRow(
                  icon: Icons.checklist_rounded,
                  title: tr('已选应用', 'Selected apps'),
                  subtitle: '${settings.perAppList.length}',
                  onTap: () => _pickAndroidApps(settings),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: p.muted,
                  ),
                ),
              SettingRow(
                icon: Icons.notifications_active_outlined,
                title: tr('通知栏实时速率', 'Live speed in notification'),
                subtitle: tr(
                  '仅亮屏时刷新，息屏自动暂停',
                  'Updates only while the screen is on',
                ),
                trailing: Switch(
                  value: settings.notifyShowSpeed,
                  onChanged: (v) =>
                      _update(settings.copyWith(notifyShowSpeed: v)),
                ),
              ),
              SettingRow(
                icon: Icons.visibility_outlined,
                title: tr('通知栏显示节点名称', 'Show node name in notification'),
                subtitle: tr(
                  '关闭后锁屏与通知栏不显示节点',
                  'Hide node on lock screen and notification',
                ),
                trailing: Switch(
                  value: settings.notifyShowNode,
                  onChanged: (v) =>
                      _update(settings.copyWith(notifyShowNode: v)),
                ),
              ),
              SettingRow(
                icon: Icons.vpn_lock_outlined,
                title: tr('系统 VPN 设置', 'System VPN settings'),
                subtitle: tr(
                  '在系统设置中开启 Always-on VPN 或管理权限',
                  'Enable Always-on VPN or manage permissions in system settings',
                ),
                onTap: () async {
                  final opened = await AndroidVpnChannel.openVpnSettings();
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
                  size: 16,
                  color: p.muted,
                ),
              ),
              SettingRow(
                icon: Icons.straighten_rounded,
                title: 'TUN MTU',
                subtitle: tr(
                  '修改后会重启 VPN 连接',
                  'Restarts the VPN connection when changed',
                ),
                onTap: () => _editTunMtu(settings),
                trailing: _MonoValue('${settings.tunMtu}'),
              ),
              SettingRow(
                icon: Icons.gpp_maybe_outlined,
                title: tr('严格路由', 'Strict route'),
                subtitle: tr(
                  '禁止应用绕过 VPN（strict_route）',
                  'Prevent apps from bypassing the VPN (strict_route)',
                ),
                trailing: Switch(
                  value: settings.tunStrictRoute,
                  onChanged: (v) =>
                      _update(settings.copyWith(tunStrictRoute: v)),
                ),
              ),
            ],
            SettingRow(
              icon: Icons.device_hub_rounded,
              title: tr('允许局域网', 'Allow LAN'),
              trailing: Switch(
                value: settings.allowLan,
                onChanged: (v) => _update(settings.copyWith(allowLan: v)),
              ),
            ),
            SettingRow(
              icon: Icons.swap_horiz_rounded,
              title: tr('混合端口', 'Mixed port'),
              onTap: () => _editNumber(
                title: tr('混合端口', 'Mixed port'),
                current: settings.mixedPort,
                min: 1024,
                max: 65535,
                mustDifferFrom: settings.clashApiPort,
                onSaved: (v) => _update(settings.copyWith(mixedPort: v)),
              ),
              trailing: _MonoValue('${settings.mixedPort}'),
            ),
            SettingRow(
              icon: Icons.api_rounded,
              title: 'Clash API',
              onTap: () => _editNumber(
                title: 'Clash API',
                current: settings.clashApiPort,
                min: 1024,
                max: 65535,
                mustDifferFrom: settings.mixedPort,
                onSaved: (v) => _update(settings.copyWith(clashApiPort: v)),
              ),
              trailing: _MonoValue('${settings.clashApiPort}'),
            ),
            SettingRow(
              icon: Icons.travel_explore_rounded,
              title: 'FakeIP',
              trailing: Switch(
                value: settings.fakeIp,
                onChanged: (v) => _update(settings.copyWith(fakeIp: v)),
              ),
            ),
            SettingRow(
              icon: Icons.language_rounded,
              title: 'IPv6',
              trailing: Switch(
                value: settings.ipv6,
                onChanged: (v) => _update(settings.copyWith(ipv6: v)),
              ),
            ),
            SettingRow(
              icon: Icons.dataset_outlined,
              title: tr('规则集 (.srs)', 'Rule-sets (.srs)'),
              trailing: Switch(
                value: settings.useRuleSets,
                onChanged: (v) => _update(settings.copyWith(useRuleSets: v)),
              ),
            ),
            SettingRow(
              icon: Icons.speed_rounded,
              title: tr('测速地址', 'Test URL'),
              subtitle: settings.delayTestUrl,
              monoSubtitle: true,
              onTap: () => _editDelayUrl(settings),
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: p.muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const SectionHeader(title: 'DNS'),
        SettingsGroup(
          children: [
            SettingRow(
              icon: Icons.dns_outlined,
              title: tr('远程 DNS', 'Remote DNS'),
              subtitle: settings.remoteDnsId == 'custom'
                  ? settings.remoteDnsCustom
                  : null,
              monoSubtitle: true,
              trailing: _MenuValue(
                label: _presetLabel(
                  DnsPresets.remote,
                  settings.remoteDnsId,
                  isZh,
                ),
                items: [
                  for (final preset in DnsPresets.remote)
                    PopupMenuItem(
                      value: preset.id,
                      child: Text(tr(preset.labelZh, preset.labelEn)),
                    ),
                ],
                onSelected: (id) {
                  if (id == 'custom') {
                    _editCustomDns(remote: true, settings: settings);
                  } else {
                    _update(settings.copyWith(remoteDnsId: id));
                  }
                },
              ),
            ),
            SettingRow(
              icon: Icons.lan_rounded,
              title: tr('直连 DNS', 'Direct DNS'),
              subtitle: settings.directDnsId == 'custom'
                  ? settings.directDnsCustom
                  : null,
              monoSubtitle: true,
              trailing: _MenuValue(
                label: _presetLabel(
                  DnsPresets.direct,
                  settings.directDnsId,
                  isZh,
                ),
                items: [
                  for (final preset in DnsPresets.direct)
                    PopupMenuItem(
                      value: preset.id,
                      child: Text(tr(preset.labelZh, preset.labelEn)),
                    ),
                ],
                onSelected: (id) {
                  if (id == 'custom') {
                    _editCustomDns(remote: false, settings: settings);
                  } else {
                    _update(settings.copyWith(directDnsId: id));
                  }
                },
              ),
            ),
            SettingRow(
              icon: Icons.speed_rounded,
              title: tr('DNS 测速并自动选择', 'Test & auto-select DNS'),
              subtitle: tr(
                '测量预设 DNS 的 TCP 延迟并选择最快',
                'Measure TCP latency of presets and pick the fastest',
              ),
              onTap: _probingDns ? null : () => _testAndPickDns(settings),
              trailing: _probingDns
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(Icons.chevron_right_rounded, size: 18, color: p.muted),
            ),
          ],
        ),
      ],
    );

    final tailscale = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: tr('扩展网络 · Tailscale', 'Extended network · Tailscale'),
        ),
        SettingsGroup(
          children: [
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
                    _update(settings.copyWith(tailscaleEnabled: v)),
              ),
            ),
            if (settings.tailscaleEnabled) ...[
              SettingRow(
                icon: Icons.key_outlined,
                title: 'Auth Key',
                subtitle: settings.tailscaleAuthKey.isEmpty
                    ? (tr(
                        '未设置（首次连接需切换日志级别为 Info 查看登录链接）',
                        'Not set (switch Logs level to Info to see the login URL)',
                      ))
                    : '••••••${settings.tailscaleAuthKey.length > 4 ? settings.tailscaleAuthKey.substring(settings.tailscaleAuthKey.length - 4) : ''}',
                onTap: () => _editTailscaleField(
                  settings: settings,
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
                  size: 18,
                  color: p.muted,
                ),
              ),
              SettingRow(
                icon: Icons.cloud_outlined,
                title: 'Control URL',
                subtitle: settings.tailscaleControlUrl.isEmpty
                    ? (tr('默认官方控制面', 'Official control plane (default)'))
                    : settings.tailscaleControlUrl,
                monoSubtitle: true,
                onTap: () => _editTailscaleField(
                  settings: settings,
                  title: 'Tailscale Control URL',
                  label: 'https://controlplane.tailscale.com',
                  current: settings.tailscaleControlUrl,
                  hint: 'https://controlplane.tailscale.com',
                  allowEmpty: true,
                  apply: (v) => settings.copyWith(tailscaleControlUrl: v),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: p.muted,
                ),
              ),
              SettingRow(
                icon: Icons.dns_outlined,
                title: 'Hostname',
                subtitle: settings.tailscaleHostname.isEmpty
                    ? (tr('默认设备名', 'System hostname'))
                    : settings.tailscaleHostname,
                monoSubtitle: true,
                onTap: () => _editTailscaleField(
                  settings: settings,
                  title: 'Tailscale Hostname',
                  label: tr('此设备在尾网中的名称', 'Node hostname in tailnet'),
                  current: settings.tailscaleHostname,
                  hint: 'routa-phone',
                  allowEmpty: true,
                  apply: (v) => settings.copyWith(tailscaleHostname: v),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: p.muted,
                ),
              ),
              SettingRow(
                icon: Icons.exit_to_app_rounded,
                title: 'Exit Node',
                subtitle: settings.tailscaleExitNode.isEmpty
                    ? (tr('不使用', 'None'))
                    : settings.tailscaleExitNode,
                monoSubtitle: true,
                onTap: () => _editTailscaleField(
                  settings: settings,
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
                  size: 18,
                  color: p.muted,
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
                  onChanged: (v) =>
                      _update(settings.copyWith(tailscaleAcceptRoutes: v)),
                ),
              ),
            ],
          ],
        ),
      ],
    );

    final integration = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: tr('自动化', 'Automation')),
        SettingsGroup(
          children: [
            SettingRow(
              icon: Icons.bolt_rounded,
              title: tr('启动时自动连接', 'Connect on launch'),
              trailing: Switch(
                value: settings.autoConnect,
                onChanged: (v) => _update(settings.copyWith(autoConnect: v)),
              ),
            ),
            SettingRow(
              icon: Icons.update_rounded,
              title: tr('自动更新订阅', 'Auto-update subscriptions'),
              trailing: Switch(
                value: settings.subAutoUpdate,
                onChanged: (v) => _update(settings.copyWith(subAutoUpdate: v)),
              ),
            ),
          ],
        ),
      ],
    );

    final updates = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: tr('更新', 'Updates')),
        SettingsGroup(
          children: [
            SettingRow(
              icon: Icons.system_update_alt_rounded,
              title: tr('检查更新', 'Check for updates'),
              subtitle: updateChecking
                  ? (tr('正在检查…', 'Checking…'))
                  : offeredVersion != null
                  ? (trArgs('发现新版本 v{0}', 'New version v{0} available', [
                      offeredVersion,
                    ]))
                  : (trArgs('当前 v{0} · 点按检查', 'Current v{0} · tap to check', [
                      appVersionName ?? '1.0.0',
                    ])),
              onTap: updateChecking ? null : _checkUpdate,
              trailing: updateChecking
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(Icons.chevron_right_rounded, size: 18, color: p.muted),
            ),
            SettingRow(
              icon: Icons.sync_rounded,
              title: tr('自动检查更新', 'Auto check for updates'),
              subtitle: tr(
                '每 24 小时最多一次，需先配置更新源',
                'At most once per 24 h, requires a feed URL',
              ),
              trailing: Switch(
                value: settings.autoCheckUpdate,
                onChanged: (v) =>
                    _update(settings.copyWith(autoCheckUpdate: v)),
              ),
            ),
            SettingRow(
              icon: Icons.link_rounded,
              title: tr('更新源地址', 'Update feed URL'),
              subtitle: settings.updateFeedUrl.trim().isEmpty
                  ? (tr('未配置', 'Not configured'))
                  : settings.updateFeedUrl.trim(),
              monoSubtitle: true,
              onTap: () => _editUpdateFeed(settings),
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: p.muted,
              ),
            ),
          ],
        ),
      ],
    );

    final diagnostics = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: tr('内核与诊断', 'Core & diagnostics')),
        SettingsGroup(
          children: [
            SettingRow(
              icon: Icons.memory_rounded,
              title: tr('内核', 'Core'),
              subtitle:
                  state.corePath ??
                  (Platform.isAndroid ? 'libbox.aar' : 'routa-core.exe'),
              monoSubtitle: true,
              trailing: RoutaPill(
                label: state.coreVersion ?? (tr('缺失', 'Missing')),
                color: state.corePath == null ? p.danger : p.success,
                mono: true,
                maxWidth: 110,
              ),
            ),
            if (!Platform.isAndroid)
              SettingRow(
                icon: Icons.refresh_rounded,
                title: tr('重新检测内核', 'Re-detect core'),
                onTap: controller.redetectCore,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: p.muted,
                ),
              ),
            SettingRow(
              icon: Icons.fact_check_outlined,
              title: tr('校验配置', 'Validate config'),
              onTap: _validating ? null : _validateConfig,
              trailing: _validating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(Icons.chevron_right_rounded, size: 18, color: p.muted),
            ),
            SettingRow(
              icon: Icons.code_rounded,
              title: tr('查看配置', 'View config'),
              onTap: () => _showConfigPreview(context),
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: p.muted,
              ),
            ),
            SettingRow(
              icon: Icons.network_check_rounded,
              title: tr('网络自检', 'Network check'),
              subtitle: tr(
                '检测内核、DNS、连通性、出口 IP 与当前节点延迟',
                'Check core, DNS, connectivity, exit IP and active node latency',
              ),
              onTap: () => showNetworkCheckDialog(context),
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: p.muted,
              ),
            ),
            SettingRow(
              icon: Icons.bug_report_outlined,
              title: tr('导出诊断日志', 'Export diagnostic logs'),
              subtitle: tr(
                '包含状态与日志，不含密钥与节点凭据',
                'Status and logs, without keys or node credentials',
              ),
              onTap: _exportDiagnostics,
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: p.muted,
              ),
            ),
          ],
        ),
      ],
    );

    final backup = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: tr('备份', 'Backup')),
        SettingsGroup(
          children: [
            SettingRow(
              icon: Icons.cloud_sync_outlined,
              title: tr('备份与同步', 'Backup & sync'),
              subtitle: tr(
                'WebDAV · 局域网互传 · 自动快照',
                'WebDAV · LAN transfer · auto snapshots',
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const BackupSyncPage()),
              ),
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: p.muted,
              ),
            ),
            SettingRow(
              icon: Icons.file_download_outlined,
              title: tr('导出配置', 'Export'),
              onTap: _exportBackup,
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: p.muted,
              ),
            ),
            SettingRow(
              icon: Icons.file_upload_outlined,
              title: tr('导入备份', 'Import'),
              onTap: _importBackup,
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: p.muted,
              ),
            ),
            SettingRow(
              icon: Icons.content_paste_go_rounded,
              title: tr('粘贴备份文本', 'Paste backup JSON'),
              onTap: () => _showPasteBackupSheet(context),
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: p.muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SectionHeader(title: tr('关于', 'About')),
        RoutaCard(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              const RoutaLogo(size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Routa',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 8),
                        RoutaPill(
                          label: 'v${appVersionName ?? '1.0.0'}',
                          color: p.accent,
                          mono: true,
                          fontSize: 10,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tr(
                        'GPLv3 · 基于 hiddify-sing-box · 零遥测',
                        'GPLv3 · hiddify-sing-box · No telemetry',
                      ),
                      style: TextStyle(fontSize: 12, color: p.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(hPad, wide ? 14 : 6, hPad, 36),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RoutaPageBar(title: tr('设置', 'Settings')),
              const SizedBox(height: 4),
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth >= 900) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              appearance,
                              const SizedBox(height: 18),
                              updates,
                              const SizedBox(height: 18),
                              backup,
                            ],
                          ),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              network,
                              const SizedBox(height: 18),
                              tailscale,
                              const SizedBox(height: 18),
                              integration,
                              const SizedBox(height: 18),
                              diagnostics,
                            ],
                          ),
                        ),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      appearance,
                      const SizedBox(height: 18),
                      network,
                      const SizedBox(height: 18),
                      tailscale,
                      const SizedBox(height: 18),
                      integration,
                      const SizedBox(height: 18),
                      diagnostics,
                      const SizedBox(height: 18),
                      updates,
                      const SizedBox(height: 18),
                      backup,
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _presetLabel(List<DnsPreset> presets, String id, bool isZh) {
    for (final p in presets) {
      if (p.id == id) return tr(p.labelZh, p.labelEn);
    }
    return presets.first.id;
  }

  Future<void> _showConfigPreview(BuildContext context) async {
    final controller = ref.read(appControllerProvider.notifier);
    final json = controller.previewConfig();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final p = ctx.palette;
        return Dialog(
          insetPadding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720, maxHeight: 600),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr('sing-box 配置', 'sing-box config'),
                          style: ctx.texts.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: tr('复制', 'Copy'),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: json));
                          if (ctx.mounted) Navigator.of(ctx).pop();
                        },
                        icon: Icon(
                          Icons.copy_rounded,
                          size: 18,
                          color: p.textSecondary,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: Icon(Icons.close_rounded, color: p.muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: p.surfaceAlt,
                        borderRadius: BorderRadius.circular(
                          RoutaTheme.radiusMd,
                        ),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          json,
                          style: TextStyle(
                            fontFamily: RoutaTheme.monoFont,
                            fontSize: 11.5,
                            height: 1.45,
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Settings controls
// -----------------------------------------------------------------------------

class _Segmented<T> extends StatelessWidget {
  const _Segmented({
    required this.value,
    required this.options,
    required this.onChanged,
    this.expand = false,
  });
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<T>(
      segments: [
        for (final option in options)
          ButtonSegment<T>(
            value: option.$1,
            label: Text(
              option.$2,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      selected: {value},
      showSelectedIcon: false,
      expandedInsets: expand ? EdgeInsets.zero : null,
      onSelectionChanged: (selection) {
        if (selection.isEmpty) return;
        final next = selection.first;
        if (next == value) return;
        onChanged(next);
      },
      style: const ButtonStyle(
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        ),
        textStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _MonoValue extends StatelessWidget {
  const _MonoValue(this.value);
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontFamily: RoutaTheme.monoFont,
            fontFeatures: RoutaTheme.tabular,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.textSecondary,
          ),
        ),
        const SizedBox(width: 2),
        Icon(Icons.chevron_right_rounded, size: 17, color: p.muted),
      ],
    );
  }
}

class _MenuValue extends StatelessWidget {
  const _MenuValue({
    required this.label,
    required this.items,
    required this.onSelected,
  });
  final String label;
  final List<PopupMenuEntry<String>> items;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PopupMenuButton<String>(
      tooltip: '',
      onSelected: onSelected,
      itemBuilder: (_) => items,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 124),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.expand_more_rounded, size: 15, color: p.muted),
          ],
        ),
      ),
    );
  }
}

Future<void> _showValidationDialog(
  BuildContext context,
  ValidationOutcome outcome,
) {
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final p = ctx.palette;
      return AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
        contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        title: Row(
          children: [
            Icon(
              outcome.ok
                  ? Icons.check_circle_rounded
                  : Icons.error_outline_rounded,
              color: outcome.ok ? p.success : p.danger,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              tr('配置校验', 'Config validation'),
              style: ctx.texts.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  outcome.ok
                      ? (tr('校验通过', 'Validation passed'))
                      : (tr('校验失败', 'Validation failed')),
                  style: TextStyle(color: p.textSecondary, fontSize: 13.5),
                ),
                if (outcome.warnings.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final w in outcome.warnings)
                    Text(
                      '• $w',
                      style: TextStyle(fontSize: 12, color: p.warning),
                    ),
                ],
                if (outcome.output.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(maxHeight: 160),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: p.surfaceAlt,
                      borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        outcome.output,
                        style: TextStyle(
                          fontFamily: RoutaTheme.monoFont,
                          fontSize: 11.5,
                          color: outcome.ok ? p.muted : p.danger,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          RoutaButton(
            label: tr('关闭', 'Close'),
            variant: RoutaButtonVariant.ghost,
            compact: true,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
      );
    },
  );
}

Future<void> _showPasteBackupSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => const _PasteBackupSheet(),
  );
}

class _PasteBackupSheet extends ConsumerStatefulWidget {
  const _PasteBackupSheet();

  @override
  ConsumerState<_PasteBackupSheet> createState() => _PasteBackupSheetState();
}

class _PasteBackupSheetState extends ConsumerState<_PasteBackupSheet> {
  final _ctrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 18 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('导入备份文本', 'Paste backup JSON'),
                  style: context.texts.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: p.muted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _ctrl,
            maxLines: 7,
            minLines: 5,
            style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12),
            decoration: InputDecoration(
              hintText: tr('粘贴 JSON 备份…', 'Paste JSON backup…'),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              RoutaButton(
                label: tr('粘贴', 'Paste'),
                icon: Icons.content_paste_rounded,
                variant: RoutaButtonVariant.tonal,
                compact: true,
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  if (data?.text != null) _ctrl.text = data!.text!;
                },
              ),
              const Spacer(),
              RoutaButton(
                label: tr('恢复', 'Restore'),
                busy: _busy,
                onPressed: _busy
                    ? null
                    : () async {
                        if (_ctrl.text.trim().isEmpty) return;
                        final ok = await showConfirmDialog(
                          context,
                          title: tr('恢复备份？', 'Restore backup?'),
                          message: tr(
                            '当前配置将被覆盖。',
                            'Current configuration will be replaced.',
                          ),
                          confirmLabel: tr('恢复', 'Restore'),
                          danger: true,
                        );
                        if (!ok || !mounted) return;
                        setState(() => _busy = true);
                        final imported = await ref
                            .read(appControllerProvider.notifier)
                            .importBackup(_ctrl.text);
                        if (!mounted) return;
                        setState(() => _busy = false);
                        if (imported && context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AndroidAppPickerDialog extends StatefulWidget {
  const _AndroidAppPickerDialog({
    required this.apps,
    required this.initialSelected,
  });
  final List<AndroidAppInfo> apps;
  final List<String> initialSelected;

  @override
  State<_AndroidAppPickerDialog> createState() =>
      _AndroidAppPickerDialogState();
}

class _AndroidAppPickerDialogState extends State<_AndroidAppPickerDialog> {
  late final Set<String> _selected = widget.initialSelected.toSet();
  String _query = '';
  bool _showSystem = false;

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filtered = widget.apps.where((app) {
      if (!_showSystem &&
          app.isSystem &&
          !_selected.contains(app.packageName)) {
        return false;
      }
      if (q.isEmpty) return true;
      return app.label.toLowerCase().contains(q) ||
          app.packageName.toLowerCase().contains(q);
    }).toList();

    return AlertDialog(
      title: Text(
        trArgs('选择应用 ({0})', 'Select apps ({0})', [_selected.length]),
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 400,
        child: Column(
          children: [
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: tr('搜索应用或包名', 'Search app or package'),
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
              ),
            ),
            const SizedBox(height: 4),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(tr('显示系统应用', 'Show system apps')),
              value: _showSystem,
              onChanged: (v) => setState(() => _showSystem = v ?? false),
            ),
            const Divider(height: 1),
            Expanded(
              child: filtered.isEmpty
                  ? Center(child: Text(tr('无匹配应用', 'No matching apps')))
                  : ListView.builder(
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final app = filtered[index];
                        final checked = _selected.contains(app.packageName);
                        return CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          value: checked,
                          title: Text(
                            app.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            app.packageName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                          onChanged: (v) => setState(() {
                            if (v == true) {
                              _selected.add(app.packageName);
                            } else {
                              _selected.remove(app.packageName);
                            }
                          }),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('取消', 'Cancel')),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(context).pop(_selected.toList()..sort()),
          child: Text(tr('保存', 'Save')),
        ),
      ],
    );
  }
}
