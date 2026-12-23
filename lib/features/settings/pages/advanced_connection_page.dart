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
        label: tr('MTU（1280–9000）', 'MTU (1280–9000)'),
        initial: '${settings.tunMtu}',
        hint: '1500',
        keyboardType: TextInputType.number,
        helper: tr('修改后会重启 VPN 连接', 'Restarts the VPN connection when changed'),
        validate: (v) {
          final parsed = int.tryParse(v);
          if (parsed == null || parsed < 1280 || parsed > 9000) {
            return tr('MTU 范围 1280–9000', 'MTU range: 1280–9000');
          }
          return null;
        },
      );
      if (value == null) return;
      final parsed = int.tryParse(value.trim());
      if (parsed != null) update(settings.copyWith(tunMtu: parsed));
    }

    void openDelayUrls() {
      Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => const DelayTestUrlsPage()),
      );
    }

    final rows = <Widget>[];
    if (Platform.isAndroid) {
      rows.addAll([
        SettingRow(
          icon: Icons.straighten_rounded,
          title: 'TUN MTU',
          subtitle: tr(
            '修改后会重启 VPN 连接',
            'Restarts the VPN connection when changed',
          ),
          onTap: editTunMtu,
          trailing: MonoValue('${settings.tunMtu}'),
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
          title: tr('需要管理员权限', 'Administrator required'),
          message: tr(
            'Windows TUN 模式会创建虚拟网卡，需要以管理员身份重启 Routa。是否立即重启？',
            'TUN mode on Windows creates a virtual adapter and requires restarting Routa as administrator. Restart now?',
          ),
          confirmLabel: tr('以管理员重启', 'Restart as admin'),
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
            tr('未授予管理员权限，已保持关闭', 'Elevation cancelled; TUN stays off'),
          );
        }
      }

      rows.addAll([
        SettingRow(
          icon: Icons.settings_ethernet_rounded,
          title: tr('系统代理', 'System proxy'),
          trailing: Switch(
            value: settings.systemProxy,
            onChanged: (v) => update(settings.copyWith(systemProxy: v)),
          ),
        ),
        SettingRow(
          icon: Icons.lan_outlined,
          title: tr('TUN 模式', 'TUN mode'),
          subtitle: Platform.isWindows
              ? (elevated
                    ? tr('已以管理员运行（内置 Wintun）', 'Running elevated (bundled Wintun)')
                    : tr('需要管理员权限，开启后将提示重启', 'Requires admin; prompts to restart'))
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
            title: tr('关闭时最小化到托盘', 'Minimize to tray on close'),
            trailing: Switch(
              value: settings.minimizeToTray,
              onChanged: (v) => update(settings.copyWith(minimizeToTray: v)),
            ),
          ),
          SettingRow(
            icon: Icons.rocket_launch_outlined,
            title: tr('开机自启', 'Launch at startup'),
            subtitle: tr('登录 Windows 后静默驻留托盘', 'Start minimized in tray on login'),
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
      title: tr('高级连接', 'Advanced connection'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionHeader(
            title: Platform.isAndroid ? 'VPN / TUN' : tr('代理模式', 'Proxy mode'),
          ),
          SettingsGroup(children: rows),
          const SizedBox(height: 20),
          SectionHeader(title: tr('本地端口与内核', 'Local ports & core')),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.device_hub_rounded,
                title: tr('允许局域网', 'Allow LAN'),
                subtitle: tr(
                  '允许同一局域网设备使用混合端口',
                  'Let devices on your LAN use the mixed port',
                ),
                trailing: Switch(
                  value: settings.allowLan,
                  onChanged: (v) => update(settings.copyWith(allowLan: v)),
                ),
              ),
              SettingRow(
                icon: Icons.swap_horiz_rounded,
                title: tr('混合端口', 'Mixed port'),
                onTap: () => editNumberSetting(
                  context: context,
                  title: tr('混合端口', 'Mixed port'),
                  current: settings.mixedPort,
                  min: 1024,
                  max: 65535,
                  mustDifferFrom: settings.clashApiPort,
                  onSaved: (v) => update(settings.copyWith(mixedPort: v)),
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
                  onSaved: (v) => update(settings.copyWith(clashApiPort: v)),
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
                title: tr('规则集 (.srs)', 'Rule-sets (.srs)'),
                subtitle: tr('启用二进制规则集匹配', 'Enable binary rule-set matching'),
                trailing: Switch(
                  value: settings.useRuleSets,
                  onChanged: (v) => update(settings.copyWith(useRuleSets: v)),
                ),
              ),
              SettingRow(
                icon: Icons.speed_rounded,
                title: tr('测速地址', 'Test URLs'),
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
        title: tr('添加测速地址', 'Add test URL'),
        label: 'URL',
        initial: '',
        hint: defaultDelayTestUrl,
        keyboardType: TextInputType.url,
        validate: (v) => validateHttpUrl(v),
      );
      if (value == null) return;
      final url = value.trim();
      final exists = urls.contains(url);
      final next = List<String>.of(urls);
      if (!exists) next.add(url);
      updateSettings(
        ref,
        settings.copyWith(delayTestUrls: next, delayTestUrl: url),
      );
      if (context.mounted) {
        showSettingsSnack(
          context,
          exists
              ? tr('已切换到该测速地址', 'Switched to this test URL')
              : tr('已添加并启用测速地址', 'Test URL added and selected'),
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
      showSettingsSnack(context, tr('已删除测速地址', 'Test URL removed'));
    }

    return RoutaSubpageScaffold(
      title: tr('测速地址', 'Latency test URLs'),
      actions: [
        IconButton(
          tooltip: tr('添加地址', 'Add URL'),
          onPressed: addUrl,
          icon: Icon(Icons.add_rounded, size: 23, color: p.accent),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionHeader(
            title: tr('测速地址', 'Test URLs'),
            subtitle: tr(
              '选择一个用于节点延迟测试',
              'Choose one for latency tests',
            ),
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
            label: tr('添加测速地址', 'Add test URL'),
            icon: Icons.add_rounded,
            variant: RoutaButtonVariant.tonal,
            expand: true,
            onPressed: addUrl,
          ),
          const SizedBox(height: 14),
          Text(
            tr(
              'HTTP 204 地址握手更少、测速更快；HTTPS 更严格但延迟会偏高。默认地址已优先使用 HTTP。',
              'HTTP 204 URLs need fewer handshakes and test faster; HTTPS is stricter but adds handshake latency. The default prefers HTTP.',
            ),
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
              borderRadius: BorderRadius.circular(14),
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
                              tr('当前使用', 'Currently used'),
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
              tooltip: tr('删除', 'Delete'),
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
