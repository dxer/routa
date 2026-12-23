import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/state/app_controller.dart';
import '../../../app/widgets/routa_widgets.dart';
import 'settings_common.dart';

class AutomationPage extends ConsumerWidget {
  const AutomationPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appControllerProvider.select((s) => s.settings));
    return RoutaSubpageScaffold(
      title: tr('自动化', 'Automation'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionHeader(title: tr('启动', 'Launch')),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.bolt_rounded,
                title: tr('启动时自动连接', 'Connect on launch'),
                subtitle: tr(
                  '打开应用后自动建立连接',
                  'Connect automatically when the app opens',
                ),
                trailing: Switch(
                  value: settings.autoConnect,
                  onChanged: (v) =>
                      updateSettings(ref, settings.copyWith(autoConnect: v)),
                ),
              ),
            ],
          ),
          if (Platform.isAndroid) ...[
            const SizedBox(height: 20),
            SectionHeader(title: tr('后台', 'Background')),
            SettingsGroup(
              children: [
                SettingRow(
                  icon: Icons.memory_rounded,
                  title: tr('后台释放界面进程', 'Release UI in background'),
                  subtitle: tr(
                    '连接时切到后台约 2 秒后退出界面进程，仅保留 VPN 内核；重新打开需冷启动',
                    'While connected, exit the UI process about 2 seconds after backgrounding and keep only the VPN core; reopening cold-starts the app',
                  ),
                  trailing: Switch(
                    value: settings.backgroundReleaseUi,
                    onChanged: (v) => updateSettings(
                      ref,
                      settings.copyWith(backgroundReleaseUi: v),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
