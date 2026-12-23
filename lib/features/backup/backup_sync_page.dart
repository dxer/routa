import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../app/l10n.dart';
import '../../app/state/app_controller.dart';
import '../../app/theme/routa_theme.dart';
import '../../app/widgets/dialogs.dart';
import '../../app/widgets/qr_scan_page.dart';
import '../../app/widgets/routa_widgets.dart';
import '../../core/backup/backup_service.dart';
import '../../core/models/app_settings.dart';
import '../../core/utils/local_dialog.dart';
import '../settings/pages/settings_common.dart';

class BackupSyncPage extends ConsumerStatefulWidget {
  const BackupSyncPage({super.key});

  @override
  ConsumerState<BackupSyncPage> createState() => _BackupSyncPageState();
}

class _BackupSyncPageState extends ConsumerState<BackupSyncPage> {
  List<BackupSnapshot> _snapshots = const [];
  String? _busy;

  @override
  void initState() {
    super.initState();
    _reloadSnapshots();
  }

  Directory get _backupsDir =>
      Directory(ref.read(repositoryProvider).backupsDir);

  void _reloadSnapshots() {
    final list = BackupService.listSnapshots(_backupsDir);
    if (mounted) {
      setState(() => _snapshots = list);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createSnapshot() async {
    if (_busy != null) return;
    setState(() => _busy = 'snapshot');
    try {
      final ctrl = ref.read(appControllerProvider.notifier);
      final retention = ref
          .read(appControllerProvider)
          .settings
          .backupRetentionCount;
      await BackupService.createLocalSnapshot(
        dir: _backupsDir,
        payload: ctrl.buildBackupJson(),
        retention: retention,
      );
      _reloadSnapshots();
      _toast(tr('已创建本地快照', 'Local snapshot created'));
    } catch (e) {
      _toast(trArgs('创建快照失败：{0}', 'Snapshot failed: {0}', [e]));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _restoreSnapshot(BackupSnapshot snap) async {
    if (_busy != null) return;
    final isZh = context.isZh;
    final ok = await showConfirmDialog(
      context,
      title: tr('恢复此本地快照？', 'Restore this snapshot?'),
      message: trArgs(
        '{0} 的快照将覆盖当前配置（恢复前会再次保存当前状态）。',
        'The snapshot from {0} will replace the current configuration (current state is snapshotted first).',
        [_fmtTime(snap.modifiedAt)],
      ),
      confirmLabel: tr('恢复', 'Restore'),
      danger: true,
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = 'snapshot-restore');
    try {
      final text = await snap.file.readAsString();
      await ref.read(appControllerProvider.notifier).importBackup(text);
      _reloadSnapshots();
    } catch (e) {
      _toast(localizeBackupError(e, isZh));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _deleteSnapshot(BackupSnapshot snap) async {
    if (_busy != null) return;
    final ok = await showConfirmDialog(
      context,
      title: tr('删除该快照？', 'Delete this snapshot?'),
      message: _fmtTime(snap.modifiedAt),
      confirmLabel: tr('删除', 'Delete'),
      danger: true,
    );
    if (ok != true) return;
    try {
      await snap.file.delete();
    } catch (_) {}
    _reloadSnapshots();
  }

  Future<void> _exportBackup() async {
    final ctrl = ref.read(appControllerProvider.notifier);
    final content = ctrl.buildBackupJson();
    try {
      final saved = await LocalDialog.saveTextFile(
        suggestedName: 'routa-backup.json',
        content: content,
        title: tr('导出备份', 'Export backup'),
      );
      if (saved != null && mounted) {
        _toast(tr('已导出备份', 'Backup exported'));
      }
    } catch (e) {
      if (!mounted) return;
      _toast(trArgs('导出失败：{0}', 'Export failed: {0}', [e]));
    }
  }

  Future<void> _importBackup() async {
    if (!LocalDialog.supportsFilePicker) {
      await _openPasteBackup();
      return;
    }
    final text = await LocalDialog.pickTextFileContent(
      title: tr('选择备份文件', 'Select backup'),
    );
    if (!mounted || text == null) return;
    if (text.trim().isEmpty) {
      _toast(tr('文件内容为空', 'The selected file is empty'));
      return;
    }
    final ok = await showConfirmDialog(
      context,
      title: tr('恢复备份？', 'Restore backup?'),
      message: tr('当前配置将被覆盖。', 'Current configuration will be replaced.'),
      confirmLabel: tr('恢复', 'Restore'),
      danger: true,
    );
    if (ok) {
      await ref.read(appControllerProvider.notifier).importBackup(text);
      _reloadSnapshots();
    }
  }

  Future<void> _openPasteBackup() async {
    await Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => const _PasteBackupPage()));
    _reloadSnapshots();
  }

  void _update(AppSettings next) {
    ref.read(appControllerProvider.notifier).updateSettings(next);
  }

  Future<void> _editWebDavUrl(AppSettings settings) async {
    final value = await showTextPromptDialog(
      context,
      title: tr('WebDAV 地址', 'WebDAV URL'),
      label: tr('远端备份文件的完整地址', 'Full URL of the remote backup file'),
      initial: settings.webDavUrl,
      hint: 'https://dav.example.com/remote.php/dav/files/me/routa/routa-backup.json',
      confirmLabel: tr('保存', 'Save'),
    );
    if (value == null) return;
    final trimmed = value.trim();
    if (trimmed.isNotEmpty) {
      final uri = Uri.tryParse(trimmed);
      if (uri == null ||
          !(uri.scheme == 'http' || uri.scheme == 'https') ||
          uri.host.isEmpty) {
        _toast(tr('请输入有效的 http(s) 地址', 'Enter a valid http(s) URL'));
        return;
      }
    }
    _update(settings.copyWith(webDavUrl: trimmed));
  }

  Future<void> _editWebDavUsername(AppSettings settings) async {
    final value = await showTextPromptDialog(
      context,
      title: tr('WebDAV 用户名', 'WebDAV username'),
      label: tr('用户名（可留空）', 'Username (optional)'),
      initial: settings.webDavUsername,
      confirmLabel: tr('保存', 'Save'),
    );
    if (value == null) return;
    _update(settings.copyWith(webDavUsername: value.trim()));
  }

  Future<void> _editWebDavPassword(AppSettings settings) async {
    final result = await showSettingsTextPage(
      context: context,
      title: tr('WebDAV 密码', 'WebDAV password'),
      label: tr('密码（仅保存在本机）', 'Password (stored locally only)'),
      initial: settings.webDavPassword,
      obscureText: true,
    );
    if (result == null || !mounted) return;
    _update(settings.copyWith(webDavPassword: result));
  }

  WebDavConfig _webDavConfig(AppSettings settings) => WebDavConfig(
    url: settings.webDavUrl,
    username: settings.webDavUsername,
    password: settings.webDavPassword,
  );

  Future<void> _runWebDav(
    String action,
    Future<void> Function(WebDavClient client, AppSettings settings) body,
  ) async {
    if (_busy != null) return;
    final isZh = context.isZh;
    final settings = ref.read(appControllerProvider).settings;
    if (settings.webDavUrl.trim().isEmpty) {
      _toast(localizeBackupError(BackupException('not_configured'), isZh));
      return;
    }
    setState(() => _busy = action);
    try {
      final client = WebDavClient(_webDavConfig(settings));
      await body(client, settings);
    } catch (e) {
      _toast(localizeBackupError(e, isZh));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _testWebDav() {
    return _runWebDav('test', (client, settings) async {
      await client.testConnection();
      _toast(tr('WebDAV 连接正常', 'WebDAV connection OK'));
    });
  }

  Future<void> _uploadWebDav() {
    return _runWebDav('upload', (client, settings) async {
      final ctrl = ref.read(appControllerProvider.notifier);
      await client.upload(ctrl.buildBackupJson());
      ctrl.updateSettings(
        ref
            .read(appControllerProvider)
            .settings
            .copyWith(lastSyncEpochMs: DateTime.now().millisecondsSinceEpoch),
      );
      _reloadSnapshots();
      _toast(tr('已上传到 WebDAV', 'Uploaded to WebDAV'));
    });
  }

  Future<void> _restoreWebDav() {
    return _runWebDav('restore', (client, settings) async {
      final remote = await client.download();
      if (remote == null) {
        _toast(tr('云端还没有备份文件', 'No backup file exists on the server yet'));
        return;
      }
      final summary = BackupService.summarize(remote);
      if (summary == null) throw BackupException('invalid_backup');
      if (!mounted) return;
      final ok = await _confirmRemoteRestore(summary);
      if (ok != true || !mounted) return;
      final ctrl = ref.read(appControllerProvider.notifier);
      final restored = await ctrl.importBackup(remote);
      if (restored) {
        ctrl.updateSettings(
          ref
              .read(appControllerProvider)
              .settings
              .copyWith(lastSyncEpochMs: DateTime.now().millisecondsSinceEpoch),
        );
        _reloadSnapshots();
      }
    });
  }

  Future<bool?> _confirmRemoteRestore(BackupSummary summary) {
    return showConfirmDialog(
      context,
      title: tr('从 WebDAV 恢复备份？', 'Restore backup from WebDAV?'),
      message: trArgs(
        '{0}\n将覆盖当前配置（恢复前会自动创建本地快照，且不含敏感凭据）。',
        '{1}\nCurrent configuration will be replaced (a local snapshot is created first; secrets are excluded).',
        [_summaryLabel(summary, true), _summaryLabel(summary, false)],
      ),
      confirmLabel: tr('恢复', 'Restore'),
      danger: true,
    );
  }

  Future<void> _smartSyncWebDav() {
    return _runWebDav('sync', (client, settings) async {
      final isZh = context.isZh;
      final ctrl = ref.read(appControllerProvider.notifier);
      final localPayload = ctrl.buildBackupJson();
      final remote = await client.download();
      if (remote == null) {
        await client.upload(localPayload);
        ctrl.updateSettings(
          ref
              .read(appControllerProvider)
              .settings
              .copyWith(lastSyncEpochMs: DateTime.now().millisecondsSinceEpoch),
        );
        _toast(
          tr(
            '云端没有备份，已上传本地配置',
            'No remote backup yet; uploaded local configuration',
          ),
        );
        return;
      }
      final summary = BackupService.summarize(remote);
      if (summary == null) throw BackupException('invalid_backup');
      if (BackupService.backupContentEquals(remote, localPayload)) {
        _toast(tr('已同步，无需操作', 'Already in sync'));
        return;
      }
      final localTime = _localModifiedTime();
      final remoteTime = summary.exportedAt;
      _SyncChoice? choice;
      if (remoteTime != null && settings.syncConflictPolicy == 'timestamp') {
        final diff = remoteTime.difference(localTime);
        if (diff.abs() <= const Duration(seconds: 2)) {
          choice = await _askConflict(
            summary,
            localTime,
            isZh,
            reason: tr(
              '云端与本地时间接近，请手动选择要保留的版本',
              'Remote and local timestamps are close; choose which version to keep',
            ),
          );
        } else if (diff > Duration.zero) {
          choice = await _askConflict(
            summary,
            localTime,
            isZh,
            reason: tr(
              '云端备份更新（时间戳优先）',
              'Remote backup is newer (timestamp policy)',
            ),
          );
        } else {
          await client.upload(localPayload);
          ctrl.updateSettings(
            ref
                .read(appControllerProvider)
                .settings
                .copyWith(
                  lastSyncEpochMs: DateTime.now().millisecondsSinceEpoch,
                ),
          );
          _reloadSnapshots();
          _toast(
            tr('本地更新，已上传覆盖云端', 'Local backup is newer; uploaded to the server'),
          );
          return;
        }
      } else {
        choice = await _askConflict(
          summary,
          localTime,
          isZh,
          reason: tr('冲突策略为手动选择', 'Conflict policy is set to manual'),
        );
      }
      if (!mounted || choice == null || choice == _SyncChoice.cancel) return;
      if (choice == _SyncChoice.restoreRemote) {
        final restored = await ctrl.importBackup(remote);
        if (restored) {
          ctrl.updateSettings(
            ref
                .read(appControllerProvider)
                .settings
                .copyWith(
                  lastSyncEpochMs: DateTime.now().millisecondsSinceEpoch,
                ),
          );
          _reloadSnapshots();
        }
      } else {
        await client.upload(localPayload);
        ctrl.updateSettings(
          ref
              .read(appControllerProvider)
              .settings
              .copyWith(lastSyncEpochMs: DateTime.now().millisecondsSinceEpoch),
        );
        _toast(tr('已用本地配置覆盖云端', 'Uploaded local configuration to the server'));
      }
    });
  }

  DateTime _localModifiedTime() {
    final store = ref.read(repositoryProvider).storeFile;
    try {
      if (store.existsSync()) return store.lastModifiedSync();
    } catch (_) {}
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  Future<_SyncChoice?> _askConflict(
    BackupSummary remote,
    DateTime localTime,
    bool isZh, {
    required String reason,
  }) {
    final state = ref.read(appControllerProvider);
    return showDialog<_SyncChoice>(
      context: context,
      builder: (ctx) {
        final p = ctx.palette;
        return AlertDialog(
          scrollable: true,
          title: Text(
            tr('同步冲突', 'Sync conflict'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  reason,
                  style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                ),
                const SizedBox(height: 12),
                _CompareCard(
                  title: tr('本地当前配置', 'This device'),
                  lines: [
                    trArgs('修改时间：{0}', 'Modified: {0}', [_fmtTime(localTime)]),
                    trArgs(
                      '{0} 个订阅 · {1} 个节点',
                      '{0} subscriptions · {1} nodes',
                      [
                        state.subscriptions.length,
                        state.subscriptions.fold<int>(
                          0,
                          (a, s) => a + s.nodes.length,
                        ),
                      ],
                    ),
                    trArgs('{0} 条自定义规则', '{0} custom rules', [
                      state.customRules.length,
                    ]),
                  ],
                ),
                const SizedBox(height: 8),
                _CompareCard(
                  title: tr('云端备份', 'Remote backup'),
                  lines: [
                    if (remote.exportedAt != null)
                      trArgs('导出时间：{0}', 'Exported: {0}', [
                        _fmtTime(remote.exportedAt!),
                      ]),
                    trArgs(
                      '{0} 个订阅 · {1} 个节点',
                      '{0} subscriptions · {1} nodes',
                      [remote.subscriptionCount, remote.nodeCount],
                    ),
                    trArgs('{0} 条自定义规则', '{0} custom rules', [
                      remote.ruleCount,
                    ]),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  tr(
                    '恢复云端前会自动保存一份本地快照。',
                    'A local snapshot is saved before restoring the remote backup.',
                  ),
                  style: TextStyle(fontSize: 11.5, color: p.muted),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(_SyncChoice.cancel),
              child: Text(tr('取消', 'Cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(_SyncChoice.uploadLocal),
              child: Text(tr('用本地覆盖云端', 'Keep local')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(_SyncChoice.restoreRemote),
              child: Text(tr('用云端恢复', 'Use remote')),
            ),
          ],
        );
      },
    );
  }

  Future<void> _shareViaLan() async {
    if (_busy != null) return;
    final isZh = context.isZh;
    setState(() => _busy = 'share');
    LanShareSession? session;
    try {
      final payload = ref
          .read(appControllerProvider.notifier)
          .buildBackupJson();
      session = await BackupService.startLanShare(payload: payload);
      if (!mounted) {
        await session.close();
        return;
      }
      setState(() => _busy = null);
      final active = session;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        constraints: const BoxConstraints(maxWidth: 560),
        builder: (_) => _LanShareSheet(session: active),
      );
    } catch (e) {
      if (mounted) _toast(localizeBackupError(e, isZh));
    } finally {
      await session?.close();
      if (mounted && _busy == 'share') setState(() => _busy = null);
    }
  }

  Future<void> _importViaLan() async {
    if (_busy != null) return;
    final isZh = context.isZh;
    final url = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => const _LanImportSheet(),
    );
    if (url == null || url.trim().isEmpty || !mounted) return;
    setState(() => _busy = 'lan-import');
    try {
      final text = await BackupService.fetchLanBackup(url.trim());
      final summary = BackupService.summarize(text);
      if (summary == null) throw BackupException('invalid_backup');
      if (!mounted) return;
      final ok = await showConfirmDialog(
        context,
        title: tr('恢复局域网的备份？', 'Restore LAN backup?'),
        message: trArgs(
          '{0}\n将覆盖当前配置（恢复前会自动创建本地快照）。',
          '{1}\nCurrent configuration will be replaced (a local snapshot is created first).',
          [_summaryLabel(summary, true), _summaryLabel(summary, false)],
        ),
        confirmLabel: tr('恢复', 'Restore'),
        danger: true,
      );
      if (ok != true || !mounted) return;
      await ref.read(appControllerProvider.notifier).importBackup(text);
      _reloadSnapshots();
    } catch (e) {
      _toast(localizeBackupError(e, isZh));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  String _summaryLabel(BackupSummary summary, bool isZh) {
    final when = summary.exportedAt == null
        ? ''
        : _fmtTime(summary.exportedAt!);
    if (isZh) {
      return [
        if (when.isNotEmpty) '导出时间：$when',
        '${summary.subscriptionCount} 个订阅 · ${summary.nodeCount} 个节点 · ${summary.ruleCount} 条自定义规则',
      ].join('\n');
    }
    return [
      if (when.isNotEmpty) 'Exported: $when',
      '${summary.subscriptionCount} subscriptions · ${summary.nodeCount} nodes · ${summary.ruleCount} custom rules',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final settings = state.settings;
    final p = context.palette;
    final busy = _busy != null;
    final lastSync = settings.lastSyncEpochMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(settings.lastSyncEpochMs)
        : null;

    final webDav = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: tr('WebDAV 同步', 'WebDAV sync')),
        RoutaCard(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MetaRow(
                icon: Icons.cloud_outlined,
                label: tr('远端文件地址', 'Remote file URL'),
                value: settings.webDavUrl.trim().isEmpty
                    ? (tr('未配置', 'Not configured'))
                    : settings.webDavUrl.trim(),
                mono: true,
                onTap: () => _editWebDavUrl(settings),
              ),
              _MetaRow(
                icon: Icons.person_outline_rounded,
                label: tr('用户名', 'Username'),
                value: settings.webDavUsername.trim().isEmpty
                    ? (tr('未设置', 'Not set'))
                    : settings.webDavUsername.trim(),
                onTap: () => _editWebDavUsername(settings),
              ),
              _MetaRow(
                icon: Icons.lock_outline_rounded,
                label: tr('密码', 'Password'),
                value: settings.webDavPassword.isEmpty
                    ? (tr('未设置', 'Not set'))
                    : '••••••••',
                onTap: () => _editWebDavPassword(settings),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('冲突策略', 'Conflict policy'),
                      style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                    ),
                  ),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: 'timestamp',
                        label: Text(tr('时间戳优先', 'Newest wins')),
                      ),
                      ButtonSegment(
                        value: 'manual',
                        label: Text(tr('手动选择', 'Ask me')),
                      ),
                    ],
                    selected: {
                      settings.syncConflictPolicy == 'manual'
                          ? 'manual'
                          : 'timestamp',
                    },
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      padding: WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      ),
                      textStyle: WidgetStatePropertyAll(
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    onSelectionChanged: (selection) {
                      if (selection.isEmpty) return;
                      _update(
                        settings.copyWith(syncConflictPolicy: selection.first),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  RoutaButton(
                    label: tr('测试连接', 'Test'),
                    variant: RoutaButtonVariant.tonal,
                    compact: true,
                    busy: _busy == 'test',
                    onPressed: busy ? null : _testWebDav,
                  ),
                  RoutaButton(
                    label: tr('上传到云端', 'Upload'),
                    icon: Icons.cloud_upload_outlined,
                    variant: RoutaButtonVariant.tonal,
                    compact: true,
                    busy: _busy == 'upload',
                    onPressed: busy ? null : _uploadWebDav,
                  ),
                  RoutaButton(
                    label: tr('从云端恢复', 'Restore'),
                    icon: Icons.cloud_download_outlined,
                    variant: RoutaButtonVariant.tonal,
                    compact: true,
                    busy: _busy == 'restore',
                    onPressed: busy ? null : _restoreWebDav,
                  ),
                  RoutaButton(
                    label: tr('智能同步', 'Smart sync'),
                    icon: Icons.sync_rounded,
                    compact: true,
                    busy: _busy == 'sync',
                    onPressed: busy ? null : _smartSyncWebDav,
                  ),
                ],
              ),
              if (lastSync != null) ...[
                const SizedBox(height: 8),
                Text(
                  trArgs('上次同步：{0}', 'Last synced: {0}', [_fmtTime(lastSync)]),
                  style: TextStyle(fontSize: 11.5, color: p.muted),
                ),
              ],
              const SizedBox(height: 6),
              Text(
                tr(
                  '备份会自动剔除 Tailscale Auth Key 与 WebDAV 密码，只保留在本机。',
                  'Backups strip the Tailscale auth key and WebDAV password; they stay on this device.',
                ),
                style: TextStyle(fontSize: 11.5, color: p.muted),
              ),
            ],
          ),
        ),
      ],
    );

    final lan = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        SectionHeader(title: tr('局域网 · 二维码互传', 'LAN · QR transfer')),
        RoutaCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr(
                  '两台设备连接同一 Wi-Fi，一台生成二维码/链接，另一台扫码或粘贴链接即可恢复。分享链接 5 分钟内有效且只能使用一次。',
                  'Connect both devices to the same Wi-Fi: one device shows a QR/link, the other scans or pastes it to restore. Links expire in 5 minutes and work once.',
                ),
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  RoutaButton(
                    label: tr('分享当前配置', 'Share this device'),
                    icon: Icons.qr_code_2_rounded,
                    compact: true,
                    busy: _busy == 'share',
                    onPressed: busy ? null : _shareViaLan,
                  ),
                  RoutaButton(
                    label: tr('从另一台设备导入', 'Import from device'),
                    icon: Icons.qr_code_scanner_rounded,
                    variant: RoutaButtonVariant.tonal,
                    compact: true,
                    busy: _busy == 'lan-import',
                    onPressed: busy ? null : _importViaLan,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );

    final snapshots = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        SectionHeader(title: tr('本地自动备份', 'Local snapshots')),
        RoutaCard(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('保留份数', 'Keep'),
                      style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                    ),
                  ),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 3, label: Text('3')),
                      ButtonSegment(value: 5, label: Text('5')),
                      ButtonSegment(value: 10, label: Text('10')),
                    ],
                    selected: {
                      [3, 5, 10].contains(settings.backupRetentionCount)
                          ? settings.backupRetentionCount
                          : 5,
                    },
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      padding: WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      ),
                      textStyle: WidgetStatePropertyAll(
                        TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    onSelectionChanged: (selection) {
                      if (selection.isEmpty) return;
                      _update(
                        settings.copyWith(
                          backupRetentionCount: selection.first,
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(
                        '启动时自动创建快照（12 小时间隔），恢复配置前也会自动保存一份。',
                        'Snapshots are created at launch (12 h throttle) and before any restore.',
                      ),
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: p.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  RoutaButton(
                    label: tr('立即备份', 'Snapshot now'),
                    icon: Icons.save_outlined,
                    variant: RoutaButtonVariant.tonal,
                    compact: true,
                    busy: _busy == 'snapshot',
                    onPressed: busy ? null : _createSnapshot,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Divider(height: 1, color: p.border),
              if (_snapshots.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    tr('暂无本地快照', 'No local snapshots yet'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: p.muted),
                  ),
                )
              else
                for (final snap in _snapshots)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(Icons.history_rounded, size: 18, color: p.muted),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _fmtTime(snap.modifiedAt),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: RoutaTheme.monoFont,
                                  fontFeatures: RoutaTheme.tabular,
                                ),
                              ),
                              Text(
                                formatBytes(snap.sizeBytes),
                                style: TextStyle(fontSize: 11, color: p.muted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: tr('恢复此快照', 'Restore snapshot'),
                          visualDensity: VisualDensity.compact,
                          onPressed: busy ? null : () => _restoreSnapshot(snap),
                          icon: Icon(
                            Icons.restore_rounded,
                            size: 19,
                            color: p.accent,
                          ),
                        ),
                        IconButton(
                          tooltip: tr('删除此快照', 'Delete snapshot'),
                          visualDensity: VisualDensity.compact,
                          onPressed: busy ? null : () => _deleteSnapshot(snap),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 19,
                            color: p.danger,
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );

    final fileBackup = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        SectionHeader(title: tr('文件备份', 'Backup files')),
        SettingsGroup(
          children: [
            SettingRow(
              icon: Icons.file_download_outlined,
              title: tr('导出配置', 'Export backup'),
              subtitle: tr(
                '保存 JSON 备份到本机或云盘',
                'Save a JSON backup to local files or cloud storage',
              ),
              onTap: busy ? null : _exportBackup,
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: p.textSecondary,
              ),
            ),
            SettingRow(
              icon: Icons.file_upload_outlined,
              title: tr('导入备份', 'Import backup'),
              subtitle: tr(
                '从 JSON 文件恢复配置',
                'Restore configuration from a JSON file',
              ),
              onTap: busy ? null : _importBackup,
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: p.textSecondary,
              ),
            ),
            SettingRow(
              icon: Icons.content_paste_go_rounded,
              title: tr('粘贴备份文本', 'Paste backup JSON'),
              subtitle: tr(
                '手动粘贴 JSON 内容恢复',
                'Restore by pasting JSON manually',
              ),
              onTap: busy ? null : _openPasteBackup,
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: p.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
                  child: RoutaPageBar(
                    title: tr('备份与同步', 'Backup & sync'),
                    leading: IconButton(
                      tooltip: tr('返回', 'Back'),
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: Icon(Icons.arrow_back_rounded, color: p.text),
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [webDav, lan, snapshots, fileBackup],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _SyncChoice { cancel, restoreRemote, uploadLocal }

String _fmtTime(DateTime t) {
  String p2(int v) => v.toString().padLeft(2, '0');
  return '${t.year}-${p2(t.month)}-${p2(t.day)} ${p2(t.hour)}:${p2(t.minute)}:${p2(t.second)}';
}

class _PasteBackupPage extends ConsumerStatefulWidget {
  const _PasteBackupPage();

  @override
  ConsumerState<_PasteBackupPage> createState() => _PasteBackupPageState();
}

class _PasteBackupPageState extends ConsumerState<_PasteBackupPage> {
  final _ctrl = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _restore() async {
    if (_busy || _ctrl.text.trim().isEmpty) return;
    final ok = await showConfirmDialog(
      context,
      title: tr('恢复备份？', 'Restore backup?'),
      message: tr('当前配置将被覆盖。', 'Current configuration will be replaced.'),
      confirmLabel: tr('恢复', 'Restore'),
      danger: true,
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final imported = await ref
        .read(appControllerProvider.notifier)
        .importBackup(_ctrl.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (imported) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RoutaSubpageScaffold(
      title: tr('导入备份文本', 'Paste backup JSON'),
      bottom: RoutaButton(
        label: tr('恢复', 'Restore'),
        icon: Icons.restore_rounded,
        expand: true,
        busy: _busy,
        onPressed: _busy ? null : _restore,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(
                    '粘贴之前导出的 JSON 备份内容；恢复前会自动保存当前快照。',
                    'Paste a previously exported JSON backup. A snapshot of the current state is saved first.',
                  ),
                  style: TextStyle(
                    fontSize: 13,
                    color: p.textSecondary,
                    height: 1.45,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  if (!mounted) return;
                  if (data?.text != null) {
                    _ctrl.text = data!.text!;
                  }
                },
                icon: const Icon(Icons.content_paste_rounded, size: 18),
                label: Text(tr('粘贴', 'Paste')),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            maxLines: 14,
            minLines: 8,
            style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12),
            decoration: InputDecoration(
              hintText: tr('粘贴 JSON 备份…', 'Paste JSON backup…'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.icon,
    required this.label,
    required this.value,
    this.mono = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool mono;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 17, color: p.muted),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 11.5, color: p.muted)),
                  const SizedBox(height: 1),
                  Text(
                    value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: p.textSecondary,
                      fontFamily: mono ? RoutaTheme.monoFont : null,
                    ),
                  ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(Icons.chevron_right_rounded, size: 18, color: p.muted),
          ],
        ),
      ),
    );
  }
}

class _CompareCard extends StatelessWidget {
  const _CompareCard({required this.title, required this.lines});
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: p.text,
            ),
          ),
          const SizedBox(height: 4),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                line,
                style: TextStyle(fontSize: 12, color: p.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}

class _LanShareSheet extends StatelessWidget {
  const _LanShareSheet({required this.session});
  final LanShareSession session;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('局域网分享配置', 'Share over LAN'),
                    style: context.texts.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: tr('关闭', 'Close'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: p.muted),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              tr(
                '用另一台设备在「备份与同步 → 从另一台设备导入」扫码或粘贴下面的链接：',
                'On the other device use Backup & sync → Import from device to scan or paste this link:',
              ),
              style: TextStyle(
                fontSize: 12,
                height: 1.4,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
                ),
                child: QrImageView(
                  data: session.url,
                  size: 210,
                  backgroundColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: p.surfaceAlt,
                borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      session.url,
                      style: TextStyle(
                        fontFamily: RoutaTheme.monoFont,
                        fontSize: 11.5,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: tr('复制链接', 'Copy link'),
                    visualDensity: VisualDensity.compact,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: session.url));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(tr('已复制链接', 'Link copied'))),
                        );
                      }
                    },
                    icon: Icon(Icons.copy_rounded, size: 17, color: p.accent),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            ValueListenableBuilder<bool>(
              valueListenable: session.fetched,
              builder: (context, fetched, _) {
                return Row(
                  children: [
                    Icon(
                      fetched
                          ? Icons.check_circle_rounded
                          : Icons.hourglass_top_rounded,
                      size: 17,
                      color: fetched ? p.success : p.muted,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        fetched
                            ? (tr(
                                '对方已获取备份，等待其确认恢复。',
                                'The other device fetched the backup and will ask to restore.',
                              ))
                            : (tr(
                                '等待连接… 链接 5 分钟内有效且只能使用一次。',
                                'Waiting… Link is valid for 5 minutes and single-use.',
                              )),
                        style: TextStyle(
                          fontSize: 12,
                          color: fetched ? p.success : p.muted,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _LanImportSheet extends StatefulWidget {
  const _LanImportSheet();

  @override
  State<_LanImportSheet> createState() => _LanImportSheetState();
}

class _LanImportSheetState extends State<_LanImportSheet> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _submit() {
    final url = _ctrl.text.trim();
    if (url.isEmpty) {
      setState(() => _error = tr('请输入分享链接', 'Enter the share link'));
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      setState(() => _error = tr('链接格式无效', 'Invalid link'));
      return;
    }
    Navigator.of(context).pop(url);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 18 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('从另一台设备导入', 'Import from another device'),
                    style: context.texts.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: tr('关闭', 'Close'),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: p.muted),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (Platform.isAndroid) ...[
              RoutaButton(
                label: tr('扫描二维码', 'Scan QR code'),
                icon: Icons.qr_code_scanner_rounded,
                expand: true,
                onPressed: () async {
                  final scanned = await scanQrCode(context);
                  if (scanned != null &&
                      scanned.trim().isNotEmpty &&
                      context.mounted) {
                    Navigator.of(context).pop(scanned.trim());
                  }
                },
              ),
              const SizedBox(height: 12),
              Text(
                tr('或粘贴分享链接', 'Or paste the share link'),
                style: TextStyle(fontSize: 12, color: p.muted),
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: _ctrl,
              keyboardType: TextInputType.url,
              style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12),
              decoration: InputDecoration(
                labelText: tr('分享链接', 'Share link'),
                hintText: 'http://192.168.x.x:port/routa/...',
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(_error!, style: TextStyle(fontSize: 12, color: p.danger)),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                RoutaButton(
                  label: tr('取消', 'Cancel'),
                  variant: RoutaButtonVariant.ghost,
                  compact: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                RoutaButton(
                  label: tr('导入', 'Import'),
                  compact: true,
                  onPressed: _submit,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
