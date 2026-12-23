import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/state/app_controller.dart';
import '../../../app/theme/routa_theme.dart';
import '../../../app/widgets/routa_widgets.dart';
import '../../../app/widgets/update_dialog.dart';
import '../../../core/update/update_controller.dart';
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
        : tr('已是最新版本', 'You are up to date');
    showSettingsSnack(context, message);
  }

  Future<void> _editFeedUrl() async {
    final settings = ref.read(appControllerProvider).settings;
    final value = await showSettingsTextPage(
      context: context,
      title: tr('更新源地址', 'Update feed URL'),
      label: tr(
        'GitHub Releases API 或 JSON 清单（留空禁用）',
        'GitHub Releases API or manifest JSON (empty to disable)',
      ),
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
      title: tr('更新与关于', 'Updates & about'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionHeader(title: tr('应用更新', 'App updates')),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.system_update_alt_rounded,
                title: tr('检查更新', 'Check for updates'),
                subtitle: updateChecking
                    ? tr('正在检查…', 'Checking…')
                    : offeredVersion != null
                    ? trArgs('发现新版本 v{0}', 'New version v{0} available', [
                        offeredVersion,
                      ])
                    : trArgs('当前 v{0} · 点按检查', 'Current v{0} · tap to check', [
                        appVersionName ?? '1.0.0',
                      ]),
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
                title: tr('自动检查更新', 'Auto check for updates'),
                subtitle: tr(
                  '每 24 小时最多一次，需先配置更新源',
                  'At most once per 24 h, requires a feed URL',
                ),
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
                title: tr('更新源地址', 'Update feed URL'),
                subtitle: settings.updateFeedUrl.trim().isEmpty
                    ? tr('未配置', 'Not configured')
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
          const SizedBox(height: 20),
          SectionHeader(title: tr('关于', 'About')),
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
                          RoutaPill(
                            label: 'v${appVersionName ?? '1.0.0'}',
                            color: p.accent,
                            mono: true,
                            fontSize: 10.5,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          'GPLv3 · 基于 hiddify-sing-box · 零遥测',
                          'GPLv3 · hiddify-sing-box · No telemetry',
                        ),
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
          RoutaCard(
            padding: const EdgeInsets.all(20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: p.accentSoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.shield_outlined, size: 20, color: p.accent),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(
                          '无遥测 · 数据仅保存在本机',
                          'No telemetry · Stored on your device',
                        ),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: p.text,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tr(
                          '不收集使用数据，不上传节点或配置；仅在你主动检查更新、同步备份或访问订阅时联网。',
                          'Usage data is never collected and nodes/configs never leave your device unless you check updates, sync backups or fetch subscriptions.',
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          color: p.textSecondary,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
