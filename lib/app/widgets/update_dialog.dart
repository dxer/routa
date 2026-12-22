import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/update/update_controller.dart';
import '../l10n.dart';
import '../theme/routa_theme.dart';
import 'routa_widgets.dart';

Future<void> showUpdateDialog(BuildContext context) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final controller = container.read(updateControllerProvider.notifier);
  final offered = container.read(updateControllerProvider).available?.version;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _UpdateDialog(),
  );
  final st = container.read(updateControllerProvider);
  if (offered != null &&
      st.available?.version == offered &&
      !st.downloading &&
      !st.verifying) {
    controller.dismissUpdate();
  }
}

class _UpdateDialog extends ConsumerWidget {
  const _UpdateDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(updateControllerProvider);
    final controller = ref.read(updateControllerProvider.notifier);
    final info = state.available;
    final isZh = context.isZh;
    final p = context.palette;
    final busy = state.downloading || state.verifying;
    final android = Platform.isAndroid;

    void close() {
      controller.dismissUpdate();
      Navigator.of(context).pop();
    }

    final notes = info?.notes.trim() ?? '';
    final hasAsset = (info?.assetUrl?.trim().isNotEmpty ?? false) && android;
    final pageUrl = info?.pageUrl?.trim() ?? '';
    final canOpenPage = pageUrl.isNotEmpty;

    return PopScope(
      canPop: !busy,
      child: Dialog(
        insetPadding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: p.accentSoft,
                        borderRadius: BorderRadius.circular(
                          RoutaTheme.radiusSm,
                        ),
                      ),
                      child: Icon(
                        Icons.system_update_alt_rounded,
                        size: 21,
                        color: p.accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isZh ? '发现新版本' : 'Update available',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: p.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'v${info?.version ?? '?'}',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: isZh ? '关闭' : 'Close',
                      onPressed: busy ? null : close,
                      icon: Icon(
                        Icons.close_rounded,
                        color: busy ? p.muted.withValues(alpha: 0.4) : p.muted,
                      ),
                    ),
                  ],
                ),
                if (state.currentVersion != null && info != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: p.surfaceAlt,
                      borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.swap_vert_rounded, size: 16, color: p.muted),
                        const SizedBox(width: 8),
                        Text(
                          'v${state.currentVersion!.name}',
                          style: TextStyle(
                            fontFamily: RoutaTheme.monoFont,
                            fontFeatures: RoutaTheme.tabular,
                            fontSize: 12.5,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 14,
                          color: p.muted,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'v${info.version}',
                          style: TextStyle(
                            fontFamily: RoutaTheme.monoFont,
                            fontFeatures: RoutaTheme.tabular,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: p.accent,
                          ),
                        ),
                        if (info.sizeBytes != null) ...[
                          const Spacer(),
                          Text(
                            formatBytes(info.sizeBytes!),
                            style: TextStyle(
                              fontFamily: RoutaTheme.monoFont,
                              fontFeatures: RoutaTheme.tabular,
                              fontSize: 11.5,
                              color: p.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  isZh ? '更新说明' : 'What\'s new',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  constraints: const BoxConstraints(maxHeight: 190),
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: p.surfaceAlt,
                    borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
                    border: Border.all(color: p.border),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      notes.isEmpty
                          ? (isZh ? '暂无更新说明' : 'No release notes provided')
                          : notes,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                ),
                if (state.downloading) ...[
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      minHeight: 6,
                      value: (state.total != null && state.total! > 0)
                          ? (state.received / state.total!).clamp(0.0, 1.0)
                          : null,
                      backgroundColor: p.border,
                      color: p.accent,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        isZh ? '正在下载…' : 'Downloading…',
                        style: TextStyle(fontSize: 12, color: p.textSecondary),
                      ),
                      const Spacer(),
                      Text(
                        state.total != null && state.total! > 0
                            ? '${formatBytes(state.received)} / ${formatBytes(state.total!)} · ${(state.received * 100 / state.total!).clamp(0, 100).round()}%'
                            : formatBytes(state.received),
                        style: TextStyle(
                          fontFamily: RoutaTheme.monoFont,
                          fontFeatures: RoutaTheme.tabular,
                          fontSize: 11.5,
                          color: p.muted,
                        ),
                      ),
                    ],
                  ),
                ],
                if (state.verifying) ...[
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: p.accent,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Text(
                        isZh ? '正在校验安装包…' : 'Verifying package…',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
                if (state.downloadError != null) ...[
                  const SizedBox(height: 12),
                  _Notice(
                    icon: Icons.error_outline_rounded,
                    color: p.danger,
                    text: localizeUpdateError(state.downloadError!, isZh),
                  ),
                ],
                if (state.installStatus == 'started') ...[
                  const SizedBox(height: 12),
                  _Notice(
                    icon: Icons.check_circle_outline_rounded,
                    color: p.success,
                    text: isZh ? '已调起系统安装器。如安装界面未出现，可点击下方重新安装。' : 'System installer launched. Tap reinstall if it did not appear.',
                  ),
                ] else if (state.installStatus == 'needs_permission') ...[
                  const SizedBox(height: 12),
                  _Notice(
                    icon: Icons.info_outline_rounded,
                    color: p.warning,
                    text: isZh ? '请在系统设置中允许 Routa 安装未知应用，然后返回点击「重新安装」。' : 'Allow Routa to install unknown apps in system settings, then come back and tap Reinstall.',
                  ),
                ] else if (state.installStatus == 'error') ...[
                  const SizedBox(height: 12),
                  _Notice(
                    icon: Icons.error_outline_rounded,
                    color: p.danger,
                    text: localizeUpdateError(
                      state.installError ?? 'install_failed',
                      isZh,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (!busy)
                      RoutaButton(
                        label: isZh ? '稍后' : 'Later',
                        variant: RoutaButtonVariant.ghost,
                        compact: true,
                        onPressed: close,
                      ),
                    if (state.downloading)
                      RoutaButton(
                        label: isZh ? '取消下载' : 'Cancel download',
                        variant: RoutaButtonVariant.ghost,
                        compact: true,
                        onPressed: controller.cancelDownload,
                      ),
                    if (!busy && canOpenPage)
                      RoutaButton(
                        label: isZh ? '打开发布页' : 'Open release page',
                        variant: RoutaButtonVariant.tonal,
                        compact: true,
                        icon: Icons.open_in_new_rounded,
                        onPressed: controller.openPage,
                      ),
                    if (!busy && hasAsset) ...[
                      if (state.downloadedPath != null)
                        RoutaButton(
                          label:
                              state.installStatus == 'needs_permission' ||
                                  state.installStatus == 'started' ||
                                  state.installStatus == 'error'
                              ? (isZh ? '重新安装' : 'Reinstall')
                              : (isZh ? '安装' : 'Install'),
                          icon: Icons.install_mobile_rounded,
                          compact: true,
                          onPressed: controller.installDownloaded,
                        )
                      else
                        RoutaButton(
                          label: state.downloadError != null
                              ? (isZh ? '重试下载' : 'Retry download')
                              : (isZh ? '下载并安装' : 'Download & install'),
                          icon: Icons.download_rounded,
                          compact: true,
                          onPressed: controller.downloadAndInstall,
                        ),
                    ] else if (!busy && !canOpenPage)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          isZh
                              ? '该更新源未提供下载地址'
                              : 'This feed provides no download link',
                          style: TextStyle(fontSize: 12, color: p.muted),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.color, required this.text});
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: p.isDark ? p.text : p.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
