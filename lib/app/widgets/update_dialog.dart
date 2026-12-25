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
  final dismissed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _UpdateDialog(),
  );
  final st = container.read(updateControllerProvider);
  if (dismissed == true &&
      offered != null &&
      st.available?.version == offered &&
      !st.downloading &&
      !st.verifying &&
      st.downloadedPath == null) {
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
      if (state.downloadedPath == null) {
        Navigator.of(context).pop(true);
      } else {
        Navigator.of(context).pop(false);
      }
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
            padding: const EdgeInsets.all(20),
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
                            context.l10n.update_available_31cc6f,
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
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: context.l10n.close_3d24bb,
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
                        Flexible(
                          child: Text(
                            'v${state.currentVersion!.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: RoutaTheme.monoFont,
                              fontFeatures: RoutaTheme.tabular,
                              fontSize: 12.5,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: 14,
                          color: p.muted,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'v${info.version}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: RoutaTheme.monoFont,
                              fontFeatures: RoutaTheme.tabular,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: p.accent,
                            ),
                          ),
                        ),
                        if (info.sizeBytes != null) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                formatBytes(info.sizeBytes!),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: RoutaTheme.monoFont,
                                  fontFeatures: RoutaTheme.tabular,
                                  fontSize: 11.5,
                                  color: p.muted,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  context.l10n.what_s_new_b04d28,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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
                          ? (context.l10n.no_release_notes_provided_d7b40a)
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
                      Flexible(
                        child: Text(
                          context.l10n.downloading_ada843,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: p.textSecondary),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.total != null && state.total! > 0
                              ? '${formatBytes(state.received)} / ${formatBytes(state.total!)} · ${(state.received * 100 / state.total!).clamp(0, 100).round()}%'
                              : formatBytes(state.received),
                          textAlign: TextAlign.end,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: RoutaTheme.monoFont,
                            fontFeatures: RoutaTheme.tabular,
                            fontSize: 11.5,
                            color: p.muted,
                          ),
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
                      Expanded(
                        child: Text(
                          context.l10n.verifying_package_eea0ec,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: p.textSecondary,
                          ),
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
                    text: context.l10n.system_installer_launched_tap_reinst_cf44a8,
                  ),
                ] else if (state.installStatus == 'needs_permission') ...[
                  const SizedBox(height: 12),
                  _Notice(
                    icon: Icons.info_outline_rounded,
                    color: p.warning,
                    text: context.l10n.allow_routa_to_install_unknown_apps_093a6a,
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
                        label: context.l10n.later_71deea,
                        variant: RoutaButtonVariant.ghost,
                        compact: true,
                        onPressed: close,
                      ),
                    if (state.downloading)
                      RoutaButton(
                        label: context.l10n.cancel_download_075830,
                        variant: RoutaButtonVariant.ghost,
                        compact: true,
                        onPressed: controller.cancelDownload,
                      ),
                    if (!busy && canOpenPage)
                      RoutaButton(
                        label: context.l10n.open_release_page_f3b68c,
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
                              ? (context.l10n.reinstall_262dda)
                              : (context.l10n.install_1dbf28),
                          icon: Icons.install_mobile_rounded,
                          compact: true,
                          onPressed: controller.installDownloaded,
                        )
                      else
                        RoutaButton(
                          label: state.downloadError != null
                              ? (context.l10n.retry_download_1a69da)
                              : (context.l10n.download_install_fe95ce),
                          icon: Icons.download_rounded,
                          compact: true,
                          onPressed: controller.downloadAndInstall,
                        ),
                    ] else if (!busy && !canOpenPage)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          context.l10n.this_feed_provides_no_download_link_8c50ad,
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
