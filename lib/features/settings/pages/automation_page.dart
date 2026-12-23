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
        ],
      ),
    );
  }
}
