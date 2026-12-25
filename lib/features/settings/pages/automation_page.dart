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
          const SizedBox(height: 20),
          SectionHeader(title: context.l10n.power_saver_section_5e2a1c),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.battery_saver_rounded,
                title: context.l10n.power_saver_title_3a9c1d,
                subtitle: Platform.isAndroid
                    ? context.l10n.power_saver_subtitle_8f4b2e
                    : context.l10n.power_saver_subtitle_desktop,
                trailing: Switch(
                  value: settings.powerSaver,
                  onChanged: (v) =>
                      updateSettings(ref, settings.copyWith(powerSaver: v)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
