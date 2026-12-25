import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/state/app_controller.dart';
import '../../../app/theme/routa_theme.dart';
import '../../../app/widgets/routa_widgets.dart';
import '../../../core/engine/android_vpn_channel.dart';
import 'settings_common.dart';

class AppearancePage extends ConsumerStatefulWidget {
  const AppearancePage({super.key});

  @override
  ConsumerState<AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends ConsumerState<AppearancePage> {
  late final Future<int?> _sdk = Platform.isAndroid
      ? AndroidVpnChannel.getSdkInt()
      : Future<int?>.value(null);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final settings = ref.watch(appControllerProvider.select((s) => s.settings));
    final controller = ref.read(appControllerProvider.notifier);
    return RoutaSubpageScaffold(
      title: context.l10n.appearance_language_298fc3,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionHeader(title: context.l10n.appearance_ba689f),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.brightness_6_outlined,
                title: context.l10n.theme_99fb78,
                bottom: SettingsSegmented<String>(
                  expand: true,
                  value: settings.themeMode,
                  options: [
                    ('system', context.l10n.system_aa847a),
                    ('light', context.l10n.light_4bc350),
                    ('dark', context.l10n.dark_be475f),
                  ],
                  onChanged: (v) =>
                      updateSettings(ref, settings.copyWith(themeMode: v)),
                ),
              ),
              FutureBuilder<int?>(
                future: _sdk,
                builder: (context, snapshot) {
                  if (Platform.isAndroid &&
                      snapshot.connectionState != ConnectionState.done) {
                    return const SizedBox.shrink();
                  }
                  final supportsDynamic =
                      Platform.isAndroid && (snapshot.data ?? 0) >= 31;
                  final useDynamic = supportsDynamic && settings.dynamicColor;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (supportsDynamic)
                        SettingRow(
                          icon: Icons.auto_awesome_outlined,
                          title: context.l10n.dynamic_color_234e5b,
                          subtitle: context.l10n.match_your_wallpaper_and_system_colo_d31c18,
                          trailing: Switch(
                            value: settings.dynamicColor,
                            onChanged: (v) => updateSettings(
                              ref,
                              settings.copyWith(dynamicColor: v),
                            ),
                          ),
                        ),
                      if (!useDynamic)
                        SettingRow(
                          icon: Icons.palette_outlined,
                          title: context.l10n.brand_accent_bb0311,
                          bottom: Padding(
                            padding: const EdgeInsets.only(top: 4, left: 2),
                            child: Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              children: [
                                for (final option in RoutaPalette.accentOptions)
                                  Semantics(
                                    selected: settings.accent == option.key,
                                    button: true,
                                    label: option.label(context.isZh),
                                    child: Tooltip(
                                      message: option.label(context.isZh),
                                      child: InkWell(
                                        customBorder: const CircleBorder(),
                                        onTap: () => updateSettings(
                                          ref,
                                          settings.copyWith(accent: option.key),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(8),
                                          child: Container(
                                            width: 32,
                                            height: 32,
                                            decoration: BoxDecoration(
                                              color: option.color,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color:
                                                    settings.accent == option.key
                                                    ? p.text
                                                    : Colors.transparent,
                                                width: 2,
                                              ),
                                            ),
                                            child: settings.accent == option.key
                                                ? Icon(
                                                    Icons.check_rounded,
                                                    size: 17,
                                                    color: RoutaPalette.onColor(option.color),
                                                  )
                                                : null,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(title: context.l10n.language_b91d33),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.translate_rounded,
                title: context.l10n.language_a5760f,
                bottom: SettingsSegmented<String>(
                  expand: true,
                  value: settings.language,
                  options: [
                    for (final language in AppLanguage.values)
                      (
                        language.code,
                        language.nativeName,
                      ),
                  ],
                  onChanged: controller.setLanguage,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
