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
  }

  Future<void> _openActivity() async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => const ActivityPage()));
    if (!mounted) return;
    final controller = ref.read(appControllerProvider.notifier);
    if (ref.read(appControllerProvider).logLevel != 'warn') {
      controller.setLogLevel('warn');
    }
  }

  void _viewConfig() {
    final json = ref.read(appControllerProvider.notifier).previewConfig();
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => _ConfigPreviewPage(json: json)),
    );
  }

  Future<void> _exportDiagnostics() async {
    final isZh = context.isZh;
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
        title: isZh ? '导出诊断日志' : 'Export diagnostic logs',
      );
      if (saved != null && mounted) {
        showSettingsSnack(context, tr('已导出诊断日志', 'Diagnostic logs exported'));
      }
    } catch (e) {
      if (!mounted) return;
      showSettingsSnack(context, trArgs('导出失败：{0}', 'Export failed: {0}', [e]));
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
      title: tr('诊断与内核', 'Diagnostics & core'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          SectionHeader(title: tr('内核', 'Core')),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.memory_rounded,
                title: tr('内核', 'Core'),
                subtitle:
                    corePath ??
                    (Platform.isAndroid ? 'libbox.aar' : 'routa-core.exe'),
                monoSubtitle: true,
                trailing: RoutaPill(
                  label: coreVersion ?? tr('缺失', 'Missing'),
                  color: corePath == null ? p.danger : p.success,
                  mono: true,
                  maxWidth: 120,
                ),
              ),
              if (!Platform.isAndroid)
                SettingRow(
                  icon: Icons.refresh_rounded,
                  title: tr('重新检测内核', 'Re-detect core'),
                  onTap: controller.redetectCore,
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: p.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(title: tr('内存占用', 'Memory usage')),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.memory_rounded,
                title: tr('内核堆内存', 'Core heap'),
                subtitle: 'Go runtime · Clash API /memory',
                trailing: _MemoryValue(bytes: memory.core),
              ),
              SettingRow(
                icon: Platform.isAndroid
                    ? Icons.phone_android_rounded
                    : Icons.desktop_windows_rounded,
                title: tr('应用总内存', 'App total'),
                subtitle: Platform.isAndroid
                    ? tr('UI 进程 + :vpn 进程 PSS', 'UI process + :vpn process PSS')
                    : (Platform.isWindows
                          ? tr(
                              'UI 进程 + routa-core.exe 工作集',
                              'UI process + routa-core.exe working set',
                            )
                          : tr('应用进程内存', 'App process memory')),
                trailing: _MemoryValue(bytes: memory.rss),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SectionHeader(title: tr('诊断工具', 'Diagnostic tools')),
          SettingsGroup(
            children: [
              SettingRow(
                icon: Icons.receipt_long_outlined,
                title: tr('活动与日志', 'Activity & logs'),
                subtitle: tr(
                  '查看活跃连接、连接历史与运行日志',
                  'Active connections, history and live logs',
                ),
                onTap: _openActivity,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
              ),
              SettingRow(
                icon: Icons.visibility_outlined,
                title: tr('首页显示活动与日志入口', 'Show Activity & logs on Home'),
                subtitle: tr(
                  '关闭后仅从诊断与内核进入',
                  'When off, open it from Diagnostics & core only',
                ),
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
                title: tr('校验配置', 'Validate config'),
                subtitle: tr(
                  '检查生成的 sing-box 配置是否可用',
                  'Check whether the generated config is valid',
                ),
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
                title: tr('查看配置', 'View config'),
                subtitle: tr(
                  '预览当前生成的 sing-box JSON',
                  'Preview the generated sing-box JSON',
                ),
                onTap: _viewConfig,
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
              ),
              SettingRow(
                icon: Icons.network_check_rounded,
                title: tr('网络自检', 'Network check'),
                subtitle: tr(
                  '检测内核、DNS、连通性、出口 IP 与当前节点延迟',
                  'Check core, DNS, connectivity, exit IP and active node latency',
                ),
                onTap: () => showNetworkCheckPage(context),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
              ),
              SettingRow(
                icon: Icons.bug_report_outlined,
                title: tr('导出诊断日志', 'Export diagnostic logs'),
                subtitle: tr(
                  '包含状态与日志，不含密钥与节点凭据',
                  'Status and logs, without keys or node credentials',
                ),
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
      title: tr('配置预览', 'Config preview'),
      actions: [
        IconButton(
          tooltip: tr('复制', 'Copy'),
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: json));
            if (context.mounted) {
              showSettingsSnack(context, tr('已复制配置', 'Config copied'));
            }
          },
          icon: Icon(Icons.copy_rounded, size: 21, color: p.textSecondary),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(RoutaTheme.radiusLg),
          ),
          child: SingleChildScrollView(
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
      title: tr('配置校验', 'Config validation'),
      bottom: RoutaButton(
        label: tr('完成', 'Done'),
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
                        ? tr('校验通过', 'Validation passed')
                        : tr('校验失败', 'Validation failed'),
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
            SectionHeader(title: tr('提示', 'Notes')),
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
            SectionHeader(title: tr('内核输出', 'Core output')),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(RoutaTheme.radiusLg),
              ),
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
