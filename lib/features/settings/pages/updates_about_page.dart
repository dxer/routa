import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/state/app_controller.dart';
import '../../../app/theme/routa_theme.dart';
import '../../../app/widgets/routa_widgets.dart';
import '../../../app/widgets/update_dialog.dart';
import '../../../core/update/update_controller.dart';
import 'privacy_page.dart';
import 'settings_common.dart';

class UpdatesAboutPage extends ConsumerStatefulWidget {
  const UpdatesAboutPage({super.key});

  @override
  ConsumerState<UpdatesAboutPage> createState() => _UpdatesAboutPageState();
}

class _UpdatesAboutPageState extends ConsumerState<UpdatesAboutPage> {
  Future<void> _checkUpdate() async {
    final controller = ref.read(updateControllerProvider.notifier);
    await controller.checkManually();
    if (!mounted) return;
    final state = ref.read(updateControllerProvider);
    final isZh = context.isZh;
    if (state.available != null) {
      await showUpdateDialog(context);
      return;
    }
    final message = state.checkError != null
        ? localizeUpdateError(state.checkError!, isZh)
        : context.l10n.you_are_up_to_date_e063c4;
    showSettingsSnack(context, message);
  }

  Future<void> _editFeedUrl() async {
    final settings = ref.read(appControllerProvider).settings;
    final value = await showSettingsTextPage(
      context: context,
      title: context.l10n.update_feed_url_16d122,
      label: context.l10n.github_releases_api_or_manifest_json_679778,
      initial: settings.updateFeedUrl,
      hint: 'https://api.github.com/repos/<owner>/<repo>/releases/latest',
      keyboardType: TextInputType.url,
      validate: (v) => validateHttpUrl(v, allowEmpty: true),
    );
    if (value == null || !mounted) return;
    final current = ref.read(appControllerProvider).settings;
    updateSettings(ref, current.copyWith(updateFeedUrl: value.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final settings = ref.watch(appControllerProvider.select((s) => s.settings));
    final updateChecking = ref.watch(
      updateControllerProvider.select((s) => s.checking),
    );
    final appVersionName = ref.watch(
      updateControllerProvider.select((s) => s.currentVersion?.name),
    );
    final offeredVersion = ref.watch(
      updateControllerProvider.select((s) => s.available?.version),
    );
    return RoutaSubpageScaffold(
      title: context.l10n.updates_about_f96fc3,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionHeader(title: context.l10n.app_updates_e08dff),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.system_update_alt_rounded,
                title: context.l10n.check_for_updates_e34a4a,
                subtitle: updateChecking
                    ? context.l10n.checking_0ce063
                    : offeredVersion != null
                    ? context.l10n.new_version_v_arg0_available_919b02(l10nArg(offeredVersion))
                    : context.l10n.current_v_arg0_tap_to_check_245808(l10nArg(appVersionName ?? '1.0.0')),
                onTap: updateChecking ? null : _checkUpdate,
                trailing: updateChecking
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: p.textSecondary,
                      ),
              ),
              SettingRow(
                icon: Icons.sync_rounded,
                title: context.l10n.auto_check_for_updates_9f2fd1,
                subtitle: context.l10n.at_most_once_per_24_h_requires_a_fee_8f4349,
                trailing: Switch(
                  value: settings.autoCheckUpdate,
                  onChanged: (v) => updateSettings(
                    ref,
                    settings.copyWith(autoCheckUpdate: v),
                  ),
                ),
              ),
              SettingRow(
                icon: Icons.link_rounded,
                title: context.l10n.update_feed_url_16d122,
                subtitle: settings.updateFeedUrl.trim().isEmpty
                    ? context.l10n.not_configured_0ece3a
                    : settings.updateFeedUrl.trim(),
                monoSubtitle: true,
                onTap: _editFeedUrl,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
          if (Platform.isAndroid) ...[
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                context.l10n.same_signature_update_hint,
                style: TextStyle(fontSize: 12, color: p.muted),
              ),
            ),
          ],
          const SizedBox(height: 20),
          SectionHeader(title: context.l10n.about_11b2a4),
          RoutaCard(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                const RoutaLogo(size: 44),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Routa',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: RoutaPill(
                              label: 'v${appVersionName ?? '1.0.0'}',
                              color: p.accent,
                              mono: true,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.l10n.gplv3_hiddify_sing_box_no_telemetry_a48c53,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: p.textSecondary,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SettingsGroup(
            children: [
              SettingNavRow(
                icon: Icons.privacy_tip_outlined,
                title: context.l10n.privacy_policy_09b498,
                subtitle: context.l10n.no_telemetry_local_only_data_permiss_769d76,
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => const PrivacyPage(),
                    settings: const RouteSettings(name: 'settings/privacy'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
