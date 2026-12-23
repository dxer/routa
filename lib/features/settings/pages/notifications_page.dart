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
      title: tr('通知与快捷方式', 'Notifications & shortcuts'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionHeader(title: tr('前台通知', 'Ongoing notification')),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.speed_rounded,
                title: tr('通知栏实时速率', 'Live speed in notification'),
                subtitle: tr(
                  '仅亮屏时刷新，息屏自动暂停',
                  'Updates only while the screen is on',
                ),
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
                title: tr('通知栏显示节点名称', 'Show node name in notification'),
                subtitle: tr(
                  '关闭后锁屏与通知栏不显示节点',
                  'Hide node on lock screen and notification',
                ),
                trailing: Switch(
                  value: settings.notifyShowNode,
                  onChanged: (v) =>
                      updateSettings(ref, settings.copyWith(notifyShowNode: v)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(title: tr('系统快捷入口', 'System shortcuts')),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.widgets_outlined,
                title: tr('快捷设置磁贴', 'Quick Settings tile'),
                subtitle: tr(
                  '在系统下拉快捷设置中添加 Routa 磁贴，一键连接或断开',
                  'Add the Routa tile in Quick Settings to connect or disconnect',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
