import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/state/app_controller.dart';
import '../../../app/theme/routa_theme.dart';
import '../../../app/widgets/routa_widgets.dart';
import '../../../core/engine/android_vpn_channel.dart';
import 'settings_common.dart';

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage>
    with WidgetsBindingObserver {
  bool? _notificationsEnabled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPermission();
    }
  }

  Future<void> _checkPermission() async {
    if (!Platform.isAndroid) return;
    final enabled = await AndroidVpnChannel.areNotificationsEnabled();
    if (mounted) {
      setState(() => _notificationsEnabled = enabled);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appControllerProvider.select((s) => s.settings));
    final p = context.palette;
    final disabled = Platform.isAndroid && _notificationsEnabled == false;

    return RoutaSubpageScaffold(
      title: context.l10n.notifications_shortcuts_579b76,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (disabled) ...[
            RoutaCard(
              color: Color.alphaBlend(
                p.warning.withValues(alpha: p.isDark ? 0.16 : 0.10),
                p.surface,
              ),
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              onTap: () => AndroidVpnChannel.openNotificationSettings(),
              child: Row(
                children: [
                  Icon(
                    Icons.notifications_off_outlined,
                    size: 22,
                    color: p.warning,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.l10n.notifications_disabled_title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: p.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.l10n.notifications_disabled_subtitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.open_in_new_rounded,
                    size: 18,
                    color: p.textSecondary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          SectionHeader(title: context.l10n.ongoing_notification_0dc31b),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.speed_rounded,
                title: context.l10n.live_speed_in_notification_4f4bb3,
                subtitle: context.l10n.updates_only_while_the_screen_is_on_6812fd,
                trailing: Switch(
                  value: settings.notifyShowSpeed,
                  onChanged: (v) => updateSettings(
                    ref,
                    settings.copyWith(notifyShowSpeed: v),
                  ),
                ),
              ),
              SettingRow(
                icon: Icons.visibility_outlined,
                title: context.l10n.show_node_name_in_notification_ae13dd,
                subtitle: context.l10n.hide_node_on_lock_screen_and_notific_e14a68,
                trailing: Switch(
                  value: settings.notifyShowNode,
                  onChanged: (v) =>
                      updateSettings(ref, settings.copyWith(notifyShowNode: v)),
                ),
              ),
              if (Platform.isAndroid && !disabled)
                SettingRow(
                  icon: Icons.settings_outlined,
                  title: context.l10n.system_notification_settings,
                  onTap: () => AndroidVpnChannel.openNotificationSettings(),
                  trailing: Icon(
                    Icons.open_in_new_rounded,
                    size: 18,
                    color: p.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(title: context.l10n.system_shortcuts_ded496),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.widgets_outlined,
                title: context.l10n.quick_settings_tile_cb1c96,
                subtitle: context.l10n.add_the_routa_tile_in_quick_settings_b3fd8b,
                trailing: Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: p.muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
