import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/state/app_controller.dart';
import '../../../app/widgets/routa_widgets.dart';
import 'settings_common.dart';

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appControllerProvider.select((s) => s.settings));
    return RoutaSubpageScaffold(
      title: context.l10n.notifications_shortcuts_579b76,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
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
              ),
            ],
          ),
        ],
      ),
    );
  }
}
