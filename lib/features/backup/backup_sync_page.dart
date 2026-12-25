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
      _toast(L10n.current.local_snapshot_created_48c1ce);
    } catch (e) {
      _toast(L10n.current.snapshot_failed_arg0_b1d90a(l10nArg(e)));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _restoreSnapshot(BackupSnapshot snap) async {
    if (_busy != null) return;
    final isZh = (L10n.language == AppLanguage.zhHans);
    final ok = await showConfirmDialog(
      context,
      title: L10n.current.restore_this_snapshot_ccd303,
      message: L10n.current.the_snapshot_from_arg0_will_replace_9088b7(l10nArg(_fmtTime(snap.modifiedAt))),
      confirmLabel: L10n.current.restore_649524,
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
      title: L10n.current.delete_this_snapshot_ec1251,
      message: _fmtTime(snap.modifiedAt),
      confirmLabel: L10n.current.delete_7a8c3e,
      danger: true,
    );
    if (ok != true) return;
    try {
      await snap.file.delete();
    } catch (_) {}
    _reloadSnapshots();
  }

  Future<void> _exportBackup() async {
    if (_busy != null) return;
    setState(() => _busy = 'export');
    try {
      final ctrl = ref.read(appControllerProvider.notifier);
      final content = ctrl.buildBackupJson();
      final saved = await LocalDialog.saveTextFile(
        suggestedName: 'routa-backup.json',
        content: content,
        title: L10n.current.export_backup_1b0b8d,
      );
      if (saved != null && mounted) {
        _toast(L10n.current.backup_exported_07a4df);
      }
    } catch (e) {
      if (!mounted) return;
      _toast(L10n.current.export_failed_arg0_1d063b(l10nArg(e)));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _importBackup() async {
    if (_busy != null) return;
    if (!LocalDialog.supportsFilePicker) {
      await _openPasteBackup();
      return;
    }
    setState(() => _busy = 'import');
    try {
      final text = await LocalDialog.pickTextFileContent(
        title: L10n.current.select_backup_7c4f23,
      );
      if (!mounted || text == null) return;
      if (text.trim().isEmpty) {
        _toast(L10n.current.the_selected_file_is_empty_23576a);
        return;
      }
      final ok = await showConfirmDialog(
        context,
        title: L10n.current.restore_backup_0b7086,
        message: L10n.current.current_configuration_will_be_replac_70e61c,
        confirmLabel: L10n.current.restore_649524,
        danger: true,
      );
      if (ok && mounted) {
        await ref.read(appControllerProvider.notifier).importBackup(text);
        if (mounted) _reloadSnapshots();
      }
    } catch (e) {
      if (!mounted) return;
      _toast(L10n.current.invalid_backup_arg0_da7274(l10nArg(e)));
    } finally {
      if (mounted) setState(() => _busy = null);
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
    final value = await showSettingsTextPage(
      context: context,
      title: L10n.current.webdav_url_b89dce,
      label: L10n.current.full_url_of_the_remote_backup_file_fe82d1,
      initial: settings.webDavUrl,
      hint: 'https://dav.example.com/remote.php/dav/files/me/routa/routa-backup.json',
      keyboardType: TextInputType.url,
      validate: (v) => validateHttpUrl(v, allowEmpty: true),
    );
    if (value == null || !mounted) return;
    _update(ref.read(appControllerProvider).settings.copyWith(webDavUrl: value.trim()));
  }

  Future<void> _editWebDavUsername(AppSettings settings) async {
    final value = await showSettingsTextPage(
      context: context,
      title: L10n.current.webdav_username_bbd6b8,
      label: L10n.current.username_optional_7f6a02,
      initial: settings.webDavUsername,
    );
    if (value == null || !mounted) return;
    _update(ref.read(appControllerProvider).settings.copyWith(webDavUsername: value.trim()));
  }

  Future<void> _editWebDavPassword(AppSettings settings) async {
    final result = await showSettingsTextPage(
      context: context,
      title: L10n.current.webdav_password_314dcb,
      label: L10n.current.password_stored_locally_only_2a4b62,
      initial: settings.webDavPassword,
      obscureText: true,
      trimResult: false,
    );
    if (result == null || !mounted) return;
    _update(ref.read(appControllerProvider).settings.copyWith(webDavPassword: result));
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
    final isZh = (L10n.language == AppLanguage.zhHans);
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
      _toast(L10n.current.webdav_connection_ok_71126c);
    });
  }

  Future<void> _uploadWebDav() {
    return _runWebDav('upload', (client, settings) async {
      final ctrl = ref.read(appControllerProvider.notifier);
      await client.upload(ctrl.buildBackupJson());
      if (!mounted) return;
      ctrl.updateSettings(
        ref
            .read(appControllerProvider)
            .settings
            .copyWith(lastSyncEpochMs: DateTime.now().millisecondsSinceEpoch),
      );
      _reloadSnapshots();
      _toast(L10n.current.uploaded_to_webdav_3c200c);
    });
  }

  Future<void> _restoreWebDav() {
    return _runWebDav('restore', (client, settings) async {
      final remote = await client.download();
      if (!mounted) return;
      if (remote == null) {
        _toast(L10n.current.no_backup_file_exists_on_the_server_a12e72);
        return;
      }
      final summary = BackupService.summarize(remote);
      if (summary == null) throw BackupException('invalid_backup');
      final ok = await _confirmRemoteRestore(summary);
      if (ok != true || !mounted) return;
      final ctrl = ref.read(appControllerProvider.notifier);
      final restored = await ctrl.importBackup(remote);
      if (restored && mounted) {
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
      title: L10n.current.restore_backup_from_webdav_81e74e,
      message: L10n.current.restore_webdav_confirm_arg0(
        _summaryLabel(summary, (L10n.language == AppLanguage.zhHans)),
      ),
      confirmLabel: L10n.current.restore_649524,
      danger: true,
    );
  }

  Future<void> _smartSyncWebDav() {
    return _runWebDav('sync', (client, settings) async {
      final isZh = (L10n.language == AppLanguage.zhHans);
      final ctrl = ref.read(appControllerProvider.notifier);
      final localPayload = ctrl.buildBackupJson();
      final remote = await client.download();
      if (!mounted) return;
      if (remote == null) {
        await client.upload(localPayload);
        if (!mounted) return;
        ctrl.updateSettings(
          ref
              .read(appControllerProvider)
              .settings
              .copyWith(lastSyncEpochMs: DateTime.now().millisecondsSinceEpoch),
        );
        _toast(
          L10n.current.no_remote_backup_yet_uploaded_local_5429f1,
        );
        return;
      }
      final summary = BackupService.summarize(remote);
      if (summary == null) throw BackupException('invalid_backup');
      if (BackupService.backupContentEquals(remote, localPayload)) {
        _toast(L10n.current.already_in_sync_96c86c);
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
            reason: L10n.current.remote_and_local_timestamps_are_clos_0fb6c7,
          );
        } else if (diff > Duration.zero) {
          choice = await _askConflict(
            summary,
            localTime,
            isZh,
            reason: L10n.current.remote_backup_is_newer_timestamp_pol_e338f9,
          );
        } else {
          await client.upload(localPayload);
          if (!mounted) return;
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
            L10n.current.local_backup_is_newer_uploaded_to_th_318ce6,
          );
          return;
        }
      } else {
        choice = await _askConflict(
          summary,
          localTime,
          isZh,
          reason: L10n.current.conflict_policy_is_set_to_manual_69afdb,
        );
      }
      if (!mounted || choice == null || choice == _SyncChoice.cancel) return;
      if (choice == _SyncChoice.restoreRemote) {
        final restored = await ctrl.importBackup(remote);
        if (restored && mounted) {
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
        if (!mounted) return;
        ctrl.updateSettings(
          ref
              .read(appControllerProvider)
              .settings
              .copyWith(lastSyncEpochMs: DateTime.now().millisecondsSinceEpoch),
        );
        _toast(L10n.current.uploaded_local_configuration_to_the_30836b);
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
            L10n.current.sync_conflict_541ec2,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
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
                  title: L10n.current.this_device_78bcaf,
                  lines: [
                    L10n.current.modified_arg0_583aaa(l10nArg(_fmtTime(localTime))),
                    L10n.current.arg0_subscriptions_arg1_nodes_c366d4(l10nArg(state.subscriptions.length), l10nArg(state.subscriptions.fold<int>(
                          0,
                          (a, s) => a + s.nodes.length,
                        ))),
                    L10n.current.arg0_custom_rules_cafa9a(l10nArg(state.customRules.length)),
                  ],
                ),
                const SizedBox(height: 8),
                _CompareCard(
                  title: L10n.current.remote_backup_93d3f2,
                  lines: [
                    if (remote.exportedAt != null)
                      L10n.current.exported_arg0_cd26e1(l10nArg(_fmtTime(remote.exportedAt!))),
                    L10n.current.arg0_subscriptions_arg1_nodes_c366d4(l10nArg(remote.subscriptionCount), l10nArg(remote.nodeCount)),
                    L10n.current.arg0_custom_rules_cafa9a(l10nArg(remote.ruleCount)),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  L10n.current.a_local_snapshot_is_saved_before_res_b96e40,
                  style: TextStyle(fontSize: 11.5, color: p.muted),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(_SyncChoice.cancel),
              child: Text(L10n.current.cancel_029402),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(_SyncChoice.uploadLocal),
              child: Text(L10n.current.keep_local_78e4fd),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(_SyncChoice.restoreRemote),
              child: Text(L10n.current.use_remote_8bdcbd),
            ),
          ],
        );
      },
    );
  }

  Future<void> _shareViaLan() async {
    if (_busy != null) return;
    final isZh = (L10n.language == AppLanguage.zhHans);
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
      await showEditorPage<void>(
        context,
        (_) => _LanShareSheet(session: active),
        maxWidth: 620,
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
    final isZh = (L10n.language == AppLanguage.zhHans);
    final url = await showEditorPage<String>(
      context,
      (_) => const _LanImportSheet(),
      maxWidth: 620,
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
        title: L10n.current.restore_lan_backup_160421,
        message: L10n.current.restore_lan_confirm_arg0(
          _summaryLabel(summary, (L10n.language == AppLanguage.zhHans)),
        ),
        confirmLabel: L10n.current.restore_649524,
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
    final l = L10n.resolve(isZh);
    final when = summary.exportedAt == null
        ? ''
        : _fmtTime(summary.exportedAt!);
    return [
      if (when.isNotEmpty) l.backup_exported_time_arg0(l10nArg(when)),
      l.backup_summary_counts_arg0_arg1_arg2(
        l10nArg(summary.subscriptionCount),
        l10nArg(summary.nodeCount),
        l10nArg(summary.ruleCount),
      ),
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
        SectionHeader(title: L10n.current.webdav_sync_752f9c),
        SettingsGroup(
          children: [
            SettingRow(
              icon: Icons.cloud_outlined,
              title: L10n.current.remote_file_url_876581,
              subtitle: settings.webDavUrl.trim().isEmpty
                  ? L10n.current.not_configured_0ece3a
                  : settings.webDavUrl.trim(),
              monoSubtitle: true,
              onTap: () => _editWebDavUrl(settings),
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: p.textSecondary,
              ),
            ),
            SettingRow(
              icon: Icons.person_outline_rounded,
              title: L10n.current.username_5cc1ad,
              subtitle: settings.webDavUsername.trim().isEmpty
                  ? L10n.current.not_set_e6d99b
                  : settings.webDavUsername.trim(),
              onTap: () => _editWebDavUsername(settings),
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: p.textSecondary,
              ),
            ),
            SettingRow(
              icon: Icons.lock_outline_rounded,
              title: L10n.current.password_35f7ff,
              subtitle: settings.webDavPassword.isEmpty
                  ? L10n.current.not_set_e6d99b
                  : '••••••••',
              onTap: () => _editWebDavPassword(settings),
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: p.textSecondary,
              ),
            ),
            SettingRow(
              icon: Icons.sync_alt_rounded,
              title: L10n.current.conflict_policy_6aa19e,
              subtitle: L10n.current.what_to_do_when_local_and_remote_dif_37a212,
              bottom: SettingsSegmented<String>(
                expand: true,
                value: settings.syncConflictPolicy == 'manual'
                    ? 'manual'
                    : 'timestamp',
                options: [
                  ('timestamp', L10n.current.newest_wins_87bb58),
                  ('manual', L10n.current.ask_me_c43ee0),
                ],
                onChanged: (v) =>
                    _update(settings.copyWith(syncConflictPolicy: v)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        RoutaCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  RoutaButton(
                    label: L10n.current.test_88e146,
                    variant: RoutaButtonVariant.tonal,
                    busy: _busy == 'test',
                    onPressed: busy ? null : _testWebDav,
                  ),
                  RoutaButton(
                    label: L10n.current.upload_392181,
                    icon: Icons.cloud_upload_outlined,
                    variant: RoutaButtonVariant.tonal,
                    busy: _busy == 'upload',
                    onPressed: busy ? null : _uploadWebDav,
                  ),
                  RoutaButton(
                    label: L10n.current.restore_ec3f63,
                    icon: Icons.cloud_download_outlined,
                    variant: RoutaButtonVariant.tonal,
                    busy: _busy == 'restore',
                    onPressed: busy ? null : _restoreWebDav,
                  ),
                  RoutaButton(
                    label: L10n.current.smart_sync_3424a9,
                    icon: Icons.sync_rounded,
                    busy: _busy == 'sync',
                    onPressed: busy ? null : _smartSyncWebDav,
                  ),
                ],
              ),
              if (lastSync != null) ...[
                const SizedBox(height: 14),
                Text(
                  L10n.current.last_synced_arg0_965546(l10nArg(_fmtTime(lastSync))),
                  style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                L10n.current.backups_strip_the_tailscale_auth_key_53e010,
                style: TextStyle(
                  fontSize: 12.5,
                  color: p.textSecondary,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final lan = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20),
        SectionHeader(title: L10n.current.lan_qr_transfer_52f9ad),
        RoutaCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.accentSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.qr_code_2_rounded,
                      size: 21,
                      color: p.accent,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      L10n.current.connect_both_devices_to_the_same_wi_c6a25e,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: p.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  RoutaButton(
                    label: L10n.current.share_this_device_7d8958,
                    icon: Icons.qr_code_2_rounded,
                    busy: _busy == 'share',
                    onPressed: busy ? null : _shareViaLan,
                  ),
                  RoutaButton(
                    label: L10n.current.import_from_device_4e97c6,
                    icon: Icons.qr_code_scanner_rounded,
                    variant: RoutaButtonVariant.tonal,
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
        const SizedBox(height: 20),
        SectionHeader(title: L10n.current.local_snapshots_db9ca3),
        RoutaCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      L10n.current.keep_b09c3b,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        color: p.text,
                      ),
                    ),
                  ),
                  SettingsSegmented<int>(
                    value: [3, 5, 10].contains(settings.backupRetentionCount)
                        ? settings.backupRetentionCount
                        : 5,
                    options: const [(3, '3'), (5, '5'), (10, '10')],
                    onChanged: (v) =>
                        _update(settings.copyWith(backupRetentionCount: v)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                L10n.current.snapshots_are_created_at_launch_12_h_78889e,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              RoutaButton(
                label: L10n.current.snapshot_now_a2fbd8,
                icon: Icons.save_outlined,
                variant: RoutaButtonVariant.tonal,
                expand: true,
                busy: _busy == 'snapshot',
                onPressed: busy ? null : _createSnapshot,
              ),
              const SizedBox(height: 12),
              Divider(
                height: 1,
                indent: 14,
                endIndent: 14,
                color: p.border.withValues(alpha: p.isDark ? 0.6 : 0.65),
              ),
              if (_snapshots.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    L10n.current.no_local_snapshots_yet_c90aaa,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: p.textSecondary),
                  ),
                )
              else
                for (final snap in _snapshots)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: p.surfaceAlt,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.history_rounded,
                            size: 19,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _fmtTime(snap.modifiedAt),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                  fontFamily: RoutaTheme.monoFont,
                                  fontFeatures: RoutaTheme.tabular,
                                  color: p.text,
                                ),
                              ),
                              Text(
                                formatBytes(snap.sizeBytes),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: p.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: L10n.current.restore_snapshot_c8eecd,
                          onPressed: busy ? null : () => _restoreSnapshot(snap),
                          icon: Icon(
                            Icons.restore_rounded,
                            size: 20,
                            color: p.accent,
                          ),
                        ),
                        IconButton(
                          tooltip: L10n.current.delete_snapshot_768c35,
                          onPressed: busy ? null : () => _deleteSnapshot(snap),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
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
        SectionHeader(title: L10n.current.backup_files_52a0a3),
        SettingsGroup(
          children: [
            SettingRow(
              icon: Icons.file_download_outlined,
              title: L10n.current.export_backup_5b5902,
              subtitle: L10n.current.save_a_json_backup_to_local_files_or_7dd7a8,
              onTap: busy ? null : _exportBackup,
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: p.textSecondary,
              ),
            ),
            SettingRow(
              icon: Icons.file_upload_outlined,
              title: L10n.current.import_backup_c0012e,
              subtitle: L10n.current.restore_configuration_from_a_json_fi_e5bf0a,
              onTap: busy ? null : _importBackup,
              trailing: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: p.textSecondary,
              ),
            ),
            SettingRow(
              icon: Icons.content_paste_go_rounded,
              title: L10n.current.paste_backup_json_f8a9b4,
              subtitle: L10n.current.restore_by_pasting_json_manually_36a535,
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

    return RoutaSubpageScaffold(
      title: L10n.current.backup_sync_7d97f4,
      maxWidth: 820,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [webDav, lan, snapshots, fileBackup],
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
      title: L10n.current.restore_backup_0b7086,
      message: L10n.current.current_configuration_will_be_replac_70e61c,
      confirmLabel: L10n.current.restore_649524,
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
      title: L10n.current.paste_backup_json_37292c,
      bottom: RoutaButton(
        label: L10n.current.restore_649524,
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
                  L10n.current.paste_a_previously_exported_json_bac_07d022,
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
                label: Text(L10n.current.paste_3ac5c3),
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
              hintText: L10n.current.paste_json_backup_8b8ff1,
            ),
          ),
        ],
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
    return RoutaCard(
      padding: const EdgeInsets.all(10),
      color: p.surfaceAlt,
      borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
      border: Border.all(color: p.border),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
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
                    L10n.current.share_over_lan_8cd285,
                    style: context.texts.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: L10n.current.close_3d24bb,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: p.muted),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              L10n.current.on_the_other_device_use_backup_sync_2514ab,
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
                    tooltip: L10n.current.copy_link_23ece7,
                    visualDensity: VisualDensity.compact,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: session.url));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(L10n.current.link_copied_8953e8)),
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
                            ? (L10n.current.the_other_device_fetched_the_backup_0d19c8)
                            : (L10n.current.waiting_link_is_valid_for_5_minutes_9a8a47),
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
      setState(() => _error = L10n.current.enter_the_share_link_d78bf0);
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      setState(() => _error = L10n.current.invalid_link_279ee2);
      return;
    }
    Navigator.of(context).pop(url);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    L10n.current.import_from_another_device_fbcba7,
                    style: context.texts.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: L10n.current.close_3d24bb,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: p.muted),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (Platform.isAndroid) ...[
              RoutaButton(
                label: L10n.current.scan_qr_code_d1f5f2,
                icon: Icons.qr_code_scanner_rounded,
                expand: true,
                onPressed: () async {
                  final navigator = Navigator.of(context);
                  final scanned = await scanQrCode(context);
                  if (!mounted || scanned == null) return;
                  final trimmed = scanned.trim();
                  if (trimmed.isEmpty) return;
                  final uri = Uri.tryParse(trimmed);
                  if (uri == null ||
                      (uri.scheme != 'http' && uri.scheme != 'https') ||
                      uri.host.isEmpty) {
                    setState(() {
                      _ctrl.text = trimmed;
                      _error = L10n.current.enter_a_valid_http_s_url_38cf78;
                    });
                    return;
                  }
                  navigator.pop(trimmed);
                },
              ),
              const SizedBox(height: 12),
              Text(
                L10n.current.or_paste_the_share_link_981cfc,
                style: TextStyle(fontSize: 12, color: p.muted),
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: _ctrl,
              keyboardType: TextInputType.url,
              style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12),
              decoration: InputDecoration(
                labelText: L10n.current.share_link_6829e9,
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
                  label: L10n.current.cancel_029402,
                  variant: RoutaButtonVariant.ghost,
                  compact: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                RoutaButton(
                  label: L10n.current.import_2b96bb,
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
