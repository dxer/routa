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
      title: context.l10n.automation_8d960c,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionHeader(title: context.l10n.launch_1cac54),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.bolt_rounded,
                title: context.l10n.connect_on_launch_a3e99d,
                subtitle: context.l10n.connect_automatically_when_the_app_o_4ef19f,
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
            SectionHeader(title: context.l10n.background_162438),
            SettingsGroup(
              children: [
                SettingRow(
                  icon: Icons.memory_rounded,
                  title: context.l10n.release_ui_in_background_3b681c,
                  subtitle: context.l10n.while_connected_exit_the_ui_process_89f7ce,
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
