import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/state/app_controller.dart';
import '../../../app/theme/routa_theme.dart';
import '../../../app/widgets/network_check_dialog.dart';
import '../../../app/widgets/routa_widgets.dart';
import '../../../core/utils/local_dialog.dart';
import '../../activity/activity_page.dart';
import 'settings_common.dart';

class DiagnosticsPage extends ConsumerStatefulWidget {
  const DiagnosticsPage({super.key});

  @override
  ConsumerState<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

class _DiagnosticsPageState extends ConsumerState<DiagnosticsPage> {
  bool _validating = false;
  Timer? _memoryTimer;

  @override
  void initState() {
    super.initState();
    _refreshMemory();
    _memoryTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) return;
      if (!ref.read(appControllerProvider).appInForeground) return;
      _refreshMemory();
    });
  }

  void _refreshMemory() {
    unawaited(ref.read(appControllerProvider.notifier).refreshMemory());
  }

  @override
  void dispose() {
    _memoryTimer?.cancel();
    super.dispose();
  }

  Future<void> _validateConfig() async {
    if (_validating) return;
    setState(() => _validating = true);
    try {
      final outcome = await ref
          .read(appControllerProvider.notifier)
          .validateConfig();
      if (!mounted) return;
      setState(() => _validating = false);
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _ValidationResultPage(outcome: outcome),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _validating = false);
      showSettingsSnack(context, e.toString());
    }
  }

  Future<void> _openActivity() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => const ActivityPage(),
        settings: const RouteSettings(name: 'activity'),
      ),
    );
    if (!mounted) return;
    if (ref.read(appControllerProvider).settings.powerSaver) {
      final controller = ref.read(appControllerProvider.notifier);
      if (ref.read(appControllerProvider).logLevel != 'warn') {
        controller.setLogLevel('warn');
      }
    }
  }

  void _viewConfig() {
    final json = ref.read(appControllerProvider.notifier).previewConfig();
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => _ConfigPreviewPage(json: json)),
    );
  }

  Future<void> _exportDiagnostics() async {
    final report = ref
        .read(appControllerProvider.notifier)
        .buildDiagnosticsReport();
    final stamp = DateTime.now().toIso8601String().replaceAll(
      RegExp(r'[:.]'),
      '-',
    );
    try {
      final saved = await LocalDialog.saveTextFile(
        suggestedName: 'routa-diagnostics-$stamp.txt',
        content: report,
        title: context.l10n.export_diagnostic_logs_title,
      );
      if (saved != null && mounted) {
        showSettingsSnack(context, context.l10n.diagnostic_logs_exported_e279d0);
      }
    } catch (e) {
      if (!mounted) return;
      showSettingsSnack(context, context.l10n.export_failed_arg0_1d063b(l10nArg(e)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final corePath = ref.watch(appControllerProvider.select((s) => s.corePath));
    final coreVersion = ref.watch(
      appControllerProvider.select((s) => s.coreVersion),
    );
    final showActivityLogEntry = ref.watch(
      appControllerProvider.select((s) => s.settings.showActivityLogEntry),
    );
    final memory = ref.watch(
      telemetryProvider.select(
        (t) => (core: t.coreMemoryBytes, rss: t.processRssBytes),
      ),
    );
    final controller = ref.read(appControllerProvider.notifier);
    return RoutaSubpageScaffold(
      title: context.l10n.diagnostics_core_6fcc6a,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionHeader(title: context.l10n.core_abe8de),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.memory_rounded,
                title: context.l10n.core_abe8de,
                subtitle:
                    corePath ??
                    (Platform.isAndroid ? 'libbox.aar' : 'routa-core.exe'),
                monoSubtitle: true,
                trailing: RoutaPill(
                  label: coreVersion ?? context.l10n.missing_a22b4f,
                  color: corePath == null ? p.danger : p.success,
                  mono: true,
                  maxWidth: 120,
                ),
              ),
              if (!Platform.isAndroid)
                SettingRow(
                  icon: Icons.refresh_rounded,
                  title: context.l10n.re_detect_core_db1c31,
                  onTap: () {
                    controller.redetectCore();
                    showSettingsSnack(
                      context,
                      context.l10n.core_redetected,
                    );
                  },
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: p.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(title: context.l10n.memory_usage_d18616),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.memory_rounded,
                title: context.l10n.core_heap_159dcd,
                subtitle: 'Go runtime · Clash API /memory',
                trailing: _MemoryValue(bytes: memory.core),
              ),
              SettingRow(
                icon: Platform.isAndroid
                    ? Icons.phone_android_rounded
                    : Icons.desktop_windows_rounded,
                title: context.l10n.app_total_9f590f,
                subtitle: Platform.isAndroid
                    ? context.l10n.ui_process_vpn_process_pss_559fbf
                    : (Platform.isWindows
                          ? context.l10n.ui_process_routa_core_exe_working_se_e34a5b
                          : context.l10n.app_process_memory_fa0d39),
                trailing: _MemoryValue(bytes: memory.rss),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(title: context.l10n.diagnostic_tools_d6a652),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.receipt_long_outlined,
                title: context.l10n.activity_logs_324fb4,
                subtitle: context.l10n.active_connections_history_and_live_ddb161,
                onTap: _openActivity,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
              ),
              SettingRow(
                icon: Icons.visibility_outlined,
                title: context.l10n.show_activity_logs_on_home_a8103a,
                subtitle: context.l10n.when_off_open_it_from_diagnostics_co_e55ba9,
                trailing: Switch(
                  value: showActivityLogEntry,
                  onChanged: (v) => updateSettings(
                    ref,
                    ref
                        .read(appControllerProvider)
                        .settings
                        .copyWith(showActivityLogEntry: v),
                  ),
                ),
              ),
              SettingRow(
                icon: Icons.fact_check_outlined,
                title: context.l10n.validate_config_9fad49,
                subtitle: context.l10n.check_whether_the_generated_config_i_a2af8a,
                onTap: _validating ? null : _validateConfig,
                trailing: _validating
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
                icon: Icons.code_rounded,
                title: context.l10n.view_config_b01c77,
                subtitle: context.l10n.preview_the_generated_sing_box_json_a0fb8e,
                onTap: _viewConfig,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
              ),
              SettingRow(
                icon: Icons.network_check_rounded,
                title: context.l10n.network_check_58441d,
                subtitle: context.l10n.check_core_dns_connectivity_exit_ip_9cb18a,
                onTap: () => showNetworkCheckPage(context),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
              ),
              SettingRow(
                icon: Icons.bug_report_outlined,
                title: context.l10n.export_diagnostic_logs_6f68bd,
                subtitle: context.l10n.status_and_logs_without_keys_or_node_3a31b5,
                onTap: _exportDiagnostics,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ConfigPreviewPage extends StatelessWidget {
  const _ConfigPreviewPage({required this.json});
  final String json;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RoutaSubpageScaffold(
      title: context.l10n.config_preview_1fc4dc,
      actions: [
        IconButton(
          tooltip: context.l10n.copy_77a3d4,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: json));
            if (context.mounted) {
              showSettingsSnack(context, context.l10n.config_copied_c344b5);
            }
          },
          icon: Icon(Icons.copy_rounded, size: 21, color: p.textSecondary),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: SizedBox(
          width: double.infinity,
          child: RoutaCard(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SelectableText(
                  json,
                  style: TextStyle(
                    fontFamily: RoutaTheme.monoFont,
                    fontSize: 12,
                    height: 1.5,
                    color: p.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ValidationResultPage extends StatelessWidget {
  const _ValidationResultPage({required this.outcome});
  final ValidationOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ok = outcome.ok;
    return RoutaSubpageScaffold(
      title: context.l10n.config_validation_eaa176,
      bottom: RoutaButton(
        label: context.l10n.done_d9887a,
        expand: true,
        onPressed: () => Navigator.of(context).pop(),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          RoutaCard(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: (ok ? p.success : p.danger).withValues(
                      alpha: p.isDark ? 0.20 : 0.12,
                    ),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    ok ? Icons.check_rounded : Icons.error_outline_rounded,
                    color: ok ? p.success : p.danger,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    ok
                        ? context.l10n.validation_passed_17ae06
                        : context.l10n.validation_failed_4c3da0,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (outcome.warnings.isNotEmpty) ...[
            const SizedBox(height: 16),
            SectionHeader(title: context.l10n.notes_099295),
            RoutaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final w in outcome.warnings)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 18,
                            color: p.warning,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              w,
                              style: TextStyle(
                                fontSize: 13,
                                color: p.text,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (outcome.output.isNotEmpty) ...[
            const SizedBox(height: 16),
            SectionHeader(title: context.l10n.core_output_667d5d),
            SizedBox(
              width: double.infinity,
              child: RoutaCard(
                padding: const EdgeInsets.all(16),
                child: SelectableText(
                  outcome.output,
                  style: TextStyle(
                    fontFamily: RoutaTheme.monoFont,
                    fontSize: 12,
                    height: 1.5,
                    color: ok ? p.textSecondary : p.danger,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MemoryValue extends StatelessWidget {
  const _MemoryValue({this.bytes});

  final int? bytes;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Text(
      bytes == null ? '—' : formatBytes(bytes!),
      style: TextStyle(
        fontFamily: RoutaTheme.monoFont,
        fontFeatures: RoutaTheme.tabular,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: p.textSecondary,
      ),
    );
  }
}
