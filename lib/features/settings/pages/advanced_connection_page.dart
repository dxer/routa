import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/state/app_controller.dart';
import '../../../app/theme/routa_theme.dart';
import '../../../app/widgets/routa_widgets.dart';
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

    Future<void> editDelayUrl() async {
      final value = await showSettingsTextPage(
        context: context,
        title: tr('测速地址', 'Latency URL'),
        label: 'URL',
        initial: settings.delayTestUrl,
        hint: 'https://www.gstatic.com/generate_204',
        keyboardType: TextInputType.url,
        validate: (v) => validateHttpUrl(v),
      );
      if (value != null) update(settings.copyWith(delayTestUrl: value));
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
          trailing: Switch(
            value: settings.tunEnabled,
            onChanged: (v) => update(settings.copyWith(tunEnabled: v)),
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
                title: tr('测速地址', 'Test URL'),
                subtitle: settings.delayTestUrl,
                monoSubtitle: true,
                onTap: editDelayUrl,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
