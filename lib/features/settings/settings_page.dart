import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/l10n.dart';
import '../../app/shell/app_route_restoration.dart';
import '../../app/state/app_controller.dart';
import '../../app/state/app_ui_state.dart';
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

class _SettingsCategoryData {
  const _SettingsCategoryData({
    required this.icon,
    required this.title,
    required this.rows,
  });
  final IconData icon;
  final String title;
  final List<Widget> rows;
}

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  int _category = 0;

  @override
  void initState() {
    super.initState();
    _category = ref
        .read(appUiStateProvider)
        .state
        .settingsCategory
        .clamp(0, 3);
  }

  String _perAppSummary(AppSettings s) {
    switch (s.perAppMode) {
      case 'exclude':
        return context.l10n.arg0_bypassed_dc32e5(l10nArg(s.perAppList.length));
      case 'include':
        return context.l10n.arg0_proxied_00495f(l10nArg(s.perAppList.length));
      default:
        return context.l10n.off_4b212d;
    }
  }

  String _dnsSummary(AppSettings s) {
    if (s.remoteDnsId == 'custom') return context.l10n.custom_2fc91a;
    for (final preset in DnsPresets.remote) {
      if (preset.id == s.remoteDnsId) {
        return preset.label(context.isZh);
      }
    }
    return context.l10n.auto_214d40;
  }

  String _notificationsSummary(AppSettings s) {
    final parts = <String>[
      if (s.notifyShowSpeed) context.l10n.speed_6465b2,
      if (s.notifyShowNode) context.l10n.node_b85017,
    ];
    return parts.isEmpty ? context.l10n.off_4b212d : parts.join(' · ');
  }

  String _appearanceSummary(AppSettings s) {
    final theme = switch (s.themeMode) {
      'light' => context.l10n.light_4bc350,
      'dark' => context.l10n.dark_be475f,
      _ => context.l10n.system_aa847a,
    };
    final lang = s.language == 'zh'
        ? '中文'
        : AppLanguage.fromCode(s.language).nativeName;
    return '$theme · $lang';
  }

  String _automationSummary(AppSettings s) {
    final parts = <String>[
      if (s.autoConnect) context.l10n.launch_455902,
      if (s.powerSaver) context.l10n.power_saver_active_6d1e7f,
    ];
    return parts.isEmpty ? context.l10n.off_4b212d : parts.join(' · ');
  }

  String _tailscaleSummary(AppSettings s) {
    if (!s.tailscaleEnabled) return context.l10n.off_4b212d;
    return s.tailscaleAuthKey.trim().isEmpty
        ? context.l10n.setup_07762e
        : context.l10n.on_b305d5;
  }

  String _connectionSummary(AppSettings s) {
    if (Platform.isAndroid) return 'TUN · ${s.mixedPort}';
    return '${s.mixedPort} · ${s.tunEnabled ? 'TUN' : (context.l10n.system_proxy_794ba6)}';
  }

  String _backupSummary(AppSettings s) =>
      s.webDavUrl.trim().isNotEmpty ? 'WebDAV' : context.l10n.local_58cd7c;

  List<Widget> _connectionRows(
    BuildContext context,
    AppSettings settings,
    int sceneCount,
    void Function(Widget) push,
  ) {
    final p = context.palette;
    return [
      if (Platform.isAndroid)
        SettingNavRow(
          icon: Icons.apps_rounded,
          title: context.l10n.per_app_proxy_3617fe,
          value: _perAppSummary(settings),
          onTap: () => push(const PerAppProxyPage()),
        ),
      SettingNavRow(
        icon: Icons.dns_rounded,
        title: 'DNS',
        value: _dnsSummary(settings),
        onTap: () => push(const DnsPage()),
      ),
      SettingNavRow(
        icon: Icons.alt_route_rounded,
        title: context.l10n.routing_rules_1176b4,
        value: context.l10n.arg0_scenes_a7f759(l10nArg(sceneCount)),
        onTap: () => push(const RoutingPage()),
      ),
      SettingNavRow(
        icon: Icons.tune_rounded,
        title: context.l10n.advanced_connection_1bc5cc,
        value: _connectionSummary(settings),
        onTap: () => push(const AdvancedConnectionPage()),
      ),
      SettingNavRow(
        icon: Icons.vpn_lock_rounded,
        title: 'Tailscale',
        value: _tailscaleSummary(settings),
        onTap: () => push(const TailscalePage()),
      ),
      if (Platform.isAndroid)
        SettingRow(
          icon: Icons.vpn_key_rounded,
          title: context.l10n.system_vpn_settings_c75427,
          onTap: () async {
            final opened = await AndroidVpnChannel.openVpnSettings();
            if (!opened && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    context.l10n.unable_to_open_system_vpn_settings_a4fa6c,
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
    ];
  }

  List<Widget> _interfaceRows(
    WidgetRef ref,
    AppSettings settings,
    void Function(Widget) push,
  ) {
    return [
      SettingNavRow(
        icon: Icons.palette_rounded,
        title: context.l10n.appearance_language_298fc3,
        value: _appearanceSummary(settings),
        onTap: () => push(const AppearancePage()),
      ),
      if (Platform.isAndroid)
        SettingNavRow(
          icon: Icons.notifications_active_rounded,
          title: context.l10n.notifications_shortcuts_579b76,
          value: _notificationsSummary(settings),
          onTap: () => push(const NotificationsPage()),
        ),
      SettingNavRow(
        icon: Icons.bolt_rounded,
        title: context.l10n.automation_8d960c,
        value: _automationSummary(settings),
        onTap: () => push(const AutomationPage()),
      ),
    ];
  }

  List<Widget> _dataRows(
    BuildContext context,
    AppSettings settings,
    String? appVersion,
    String? availableVersion,
    void Function(Widget) push,
  ) {
    final p = context.palette;
    final hasUpdate = availableVersion != null && availableVersion.isNotEmpty;
    return [
      SettingNavRow(
        icon: Icons.cloud_sync_rounded,
        title: context.l10n.backup_sync_7d97f4,
        value: _backupSummary(settings),
        onTap: () => push(const BackupSyncPage()),
      ),
      SettingNavRow(
        icon: Icons.system_update_alt_rounded,
        title: context.l10n.updates_about_f96fc3,
        value: hasUpdate
            ? context.l10n.new_v_arg0_21c342(l10nArg(availableVersion))
            : 'v${appVersion ?? '1.0.0'}',
        valueColor: hasUpdate ? p.accent : null,
        onTap: () => push(const UpdatesAboutPage()),
      ),
    ];
  }

  List<Widget> _advancedRows(
    BuildContext context, {
    required String? coreVersion,
    required bool hasCorePath,
    required void Function(Widget) push,
  }) {
    final p = context.palette;
    return [
      SettingNavRow(
        icon: Icons.memory_rounded,
        title: context.l10n.diagnostics_core_6fcc6a,
        value: coreVersion ?? context.l10n.missing_a22b4f,
        monoValue: coreVersion != null,
        valueColor: !hasCorePath ? p.danger : null,
        onTap: () => push(const DiagnosticsPage()),
      ),
    ];
  }

  Widget _buildNarrow(
    BuildContext context, {
    required List<_SettingsCategoryData> categories,
    required double hPad,
  }) {
    final p = context.palette;
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          primary: false,
          automaticallyImplyLeading: false,
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: p.bg,
          surfaceTintColor: Colors.transparent,
          toolbarHeight: (68 * MediaQuery.textScalerOf(context).scale(1.0))
              .clamp(68.0, 96.0),
          titleSpacing: 0,
          title: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: RoutaPageBar(title: context.l10n.settings_175f87),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 36),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < categories.length; i++) ...[
                      if (i > 0) const SizedBox(height: 22),
                      SectionHeader(title: categories[i].title),
                      SettingsGroup(children: categories[i].rows),
                    ],
                    const SizedBox(height: 26),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.shield_rounded, size: 16, color: p.muted),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            context.l10n.no_telemetry_stored_on_your_device_730dd8,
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
          ),
        ),
      ],
    );
  }

  Widget _buildWide(
    BuildContext context, {
    required List<_SettingsCategoryData> categories,
    required double hPad,
  }) {
    final p = context.palette;
    final selected = _category.clamp(0, categories.length - 1);
    final active = categories[selected];
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RoutaPageBar(title: context.l10n.settings_175f87),
              const SizedBox(height: 8),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 280,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < categories.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _CategoryTile(
                                  icon: categories[i].icon,
                                  title: categories[i].title,
                                  selected: selected == i,
                                  onTap: () {
                                    if (selected == i) return;
                                    hapticSelect();
                                    ref
                                        .read(appUiStateProvider)
                                        .setSettingsCategory(i);
                                    setState(() => _category = i);
                                  },
                                ),
                              ),
                            const SizedBox(height: 16),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.shield_outlined,
                                    size: 16,
                                    color: p.muted,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      context.l10n.no_telemetry_stored_on_your_device_730dd8,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: p.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 28),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(4, 4, 4, 32),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 160),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeIn,
                          child: Column(
                            key: ValueKey(selected),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 4,
                                  bottom: 4,
                                ),
                                child: Text(
                                  active.title,
                                  style: context.texts.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              SettingsGroup(children: active.rows),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appControllerProvider.select((s) => s.settings));
    final sceneCount = ref.watch(
      appControllerProvider.select((s) => s.scenes.length),
    );
    final coreVersion = ref.watch(
      appControllerProvider.select((s) => s.coreVersion),
    );
    final hasCorePath = ref.watch(
      appControllerProvider.select((s) => s.corePath != null),
    );
    final appVersion = ref.watch(
      updateControllerProvider.select((s) => s.currentVersion?.name),
    );
    final availableVersion = ref.watch(
      updateControllerProvider.select((s) => s.available?.version),
    );

    void push(Widget page) {
      final name = restorableRouteNameForPage(page);
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => page,
          settings: name == null ? null : RouteSettings(name: name),
        ),
      );
    }

    final categories = [
      _SettingsCategoryData(
        icon: Icons.palette_outlined,
        title: context.l10n.interface_automation_62d515,
        rows: _interfaceRows(ref, settings, push),
      ),
      _SettingsCategoryData(
        icon: Icons.wifi_tethering_rounded,
        title: context.l10n.connection_network_a55131,
        rows: _connectionRows(context, settings, sceneCount, push),
      ),
      _SettingsCategoryData(
        icon: Icons.cloud_sync_outlined,
        title: context.l10n.data_updates_33d8ba,
        rows: _dataRows(context, settings, appVersion, availableVersion, push),
      ),
      _SettingsCategoryData(
        icon: Icons.tune_rounded,
        title: context.l10n.advanced_5fce65,
        rows: _advancedRows(
          context,
          coreVersion: coreVersion,
          hasCorePath: hasCorePath,
          push: push,
        ),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 960;
        final hPad = wide ? 32.0 : 16.0;
        if (wide) {
          return _buildWide(context, categories: categories, hPad: hPad);
        }
        return _buildNarrow(context, categories: categories, hPad: hPad);
      },
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: selected ? p.accentSoft : p.surface,
      borderRadius: BorderRadius.circular(RoutaTheme.radiusLg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: Icon(
                  icon,
                  size: 22,
                  color: selected ? p.accent : p.textSecondary,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? p.accent : p.text,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
