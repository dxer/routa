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
      title: tr('外观与语言', 'Appearance & language'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionHeader(title: tr('外观', 'Appearance')),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.brightness_6_outlined,
                title: tr('主题', 'Theme'),
                bottom: SettingsSegmented<String>(
                  expand: true,
                  value: settings.themeMode,
                  options: [
                    ('system', tr('跟随系统', 'System')),
                    ('light', tr('浅色', 'Light')),
                    ('dark', tr('深色', 'Dark')),
                  ],
                  onChanged: (v) =>
                      updateSettings(ref, settings.copyWith(themeMode: v)),
                ),
              ),
              FutureBuilder<int?>(
                future: _sdk,
                builder: (context, snapshot) {
                  final supportsDynamic =
                      Platform.isAndroid && (snapshot.data ?? 0) >= 31;
                  final useDynamic = supportsDynamic && settings.dynamicColor;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (supportsDynamic)
                        SettingRow(
                          icon: Icons.auto_awesome_outlined,
                          title: tr('动态取色', 'Dynamic color'),
                          subtitle: tr(
                            '跟随系统壁纸与主题色',
                            'Match your wallpaper and system colors',
                          ),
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
                          title: tr('品牌强调色', 'Brand accent'),
                          bottom: Padding(
                            padding: const EdgeInsets.only(top: 4, left: 2),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final option in RoutaPalette.accentOptions)
                                  Tooltip(
                                    message: tr(option.labelZh, option.labelEn),
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: () => updateSettings(
                                        ref,
                                        settings.copyWith(accent: option.key),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(4),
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
                                                  color:
                                                      option.color
                                                              .computeLuminance() >
                                                          0.6
                                                      ? Colors.black
                                                      : Colors.white,
                                                )
                                              : null,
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
          SectionHeader(title: tr('首页', 'Home')),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.article_outlined,
                title: tr('显示活动与日志入口', 'Show Activity & logs entry'),
                subtitle: tr(
                  '关闭后首页实时活动卡片不显示入口',
                  'Hide the shortcut on the Live activity card',
                ),
                trailing: Switch(
                  value: settings.showActivityLogEntry,
                  onChanged: (v) => updateSettings(
                    ref,
                    settings.copyWith(showActivityLogEntry: v),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(title: tr('语言', 'Language')),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.translate_rounded,
                title: tr('界面语言', 'Language'),
                bottom: SettingsSegmented<String>(
                  expand: true,
                  value: settings.language,
                  options: [
                    for (final language in AppLanguage.values)
                      (
                        language.code,
                        language.code == 'zh' ? '简体中文' : language.nativeName,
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
