import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:routa/app/state/app_controller.dart';
import 'package:routa/core/backup/backup_service.dart';
import 'package:routa/core/engine/engine_service.dart';
import 'package:routa/core/models/app_settings.dart';
import 'package:routa/core/routing/rule_set_manager.dart';
import 'package:routa/core/storage/app_repository.dart';

const _node =
    'vless://11111111-2222-3333-4444-555555555555@hk.example.com:443?encryption=none&security=tls&sni=hk.example.com&type=ws&path=%2Fws#HK-01';

Future<({ProviderContainer container, AppController ctrl, Directory dir})>
_setup() async {
  final tempDir = Directory.systemTemp.createTempSync('routa_backup_test_');
  final repo = await AppRepository.load(overrideDataDir: tempDir.path);
  final ruleSets = RuleSetManager(tempDir);
  final engine = EngineService(repo: repo, ruleSets: ruleSets);
  final container = ProviderContainer(
    overrides: [
      repositoryProvider.overrideWithValue(repo),
      ruleSetManagerProvider.overrideWithValue(ruleSets),
      engineProvider.overrideWithValue(engine),
    ],
  );
  final ctrl = container.read(appControllerProvider.notifier);
  return (container: container, ctrl: ctrl, dir: tempDir);
}

void main() {
  group('Backup payload sanitization', () {
    test('secrets are stripped and local secrets survive a restore', () async {
      final ctx = await _setup();
      addTearDown(() async {
        ctx.container.dispose();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        try {
          if (ctx.dir.existsSync()) ctx.dir.deleteSync(recursive: true);
        } catch (_) {}
      });
      await ctx.ctrl.importPayload(_node, customName: 'Sub');

      ctx.ctrl.updateSettings(
        const AppSettings(
          tailscaleAuthKey: 'tskey-secret-123',
          webDavUrl: 'https://dav.example.com/backup.json',
          webDavUsername: 'alice',
          webDavPassword: 'dav-secret-456',
        ),
      );
      final payload = ctx.ctrl.buildBackupJson();
      expect(payload, isNot(contains('tskey-secret-123')));
      expect(payload, isNot(contains('dav-secret-456')));
      expect(payload, contains('https://dav.example.com/backup.json'));
      expect(payload, contains('HK-01'));

      final decoded = jsonDecode(payload) as Map<String, dynamic>;
      final settingsJson = decoded['settings'] as Map<String, dynamic>;
      expect(settingsJson['tailscaleAuthKey'], '');
      expect(settingsJson['webDavPassword'], '');

      final ok = await ctx.ctrl.importBackup(payload);
      expect(ok, isTrue);
      final state = ctx.container.read(appControllerProvider);
      expect(state.settings.tailscaleAuthKey, 'tskey-secret-123');
      expect(state.settings.webDavPassword, 'dav-secret-456');
      expect(state.subscriptions, hasLength(1));
    });

    test('AppSettings persists backup and WebDAV preferences', () {
      const settings = AppSettings(
        webDavUrl: 'https://dav.example.com/backup.json',
        webDavUsername: 'alice',
        webDavPassword: 'secret',
        syncConflictPolicy: 'manual',
        backupRetentionCount: 10,
        lastSyncEpochMs: 42,
      );
      final decoded = AppSettings.fromJson(settings.toJson());
      expect(decoded.webDavUrl, 'https://dav.example.com/backup.json');
      expect(decoded.webDavUsername, 'alice');
      expect(decoded.webDavPassword, 'secret');
      expect(decoded.syncConflictPolicy, 'manual');
      expect(decoded.backupRetentionCount, 10);
      expect(decoded.lastSyncEpochMs, 42);
    });
  });

  group('Local snapshots', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('routa_snapshots_'));
    tearDown(() {
      try {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('retention keeps the newest N snapshots', () async {
      final base = DateTime(2026, 1, 1, 10, 0, 0);
      for (var i = 0; i < 5; i++) {
        final file = await BackupService.createLocalSnapshot(
          dir: dir,
          payload: '{"exportedAt":"2026-01-01T10:00:0$i.000","version":$i}',
          retention: 3,
          now: base.add(Duration(minutes: i)),
        );
        expect(file, isNotNull);
      }
      final list = BackupService.listSnapshots(dir);
      expect(list, hasLength(3));
      expect(list.first.file.readAsStringSync(), contains('"version":4'));
      expect(list.last.file.readAsStringSync(), contains('"version":2'));
    });

    test('minInterval throttles automatic snapshots', () async {
      final first = await BackupService.createLocalSnapshot(
        dir: dir,
        payload: '{}',
        retention: 3,
        minInterval: const Duration(hours: 12),
      );
      expect(first, isNotNull);
      final skipped = await BackupService.createLocalSnapshot(
        dir: dir,
        payload: '{}',
        retention: 3,
        minInterval: const Duration(hours: 12),
      );
      expect(skipped, isNull);
      final later = await BackupService.createLocalSnapshot(
        dir: dir,
        payload: '{}',
        retention: 3,
        minInterval: const Duration(hours: 12),
        now: DateTime.now().add(const Duration(hours: 13)),
      );
      expect(later, isNotNull);
      expect(BackupService.listSnapshots(dir), hasLength(2));
    });

    test('summarize extracts counts and exported time', () {
      final payload = jsonEncode({
        'app': 'routa',
        'exportedAt': '2026-12-23T10:00:00.000',
        'subscriptions': [
          {
            'nodes': [
              {'tag': 'a'},
              {'tag': 'b'},
            ],
          },
          {
            'nodes': [
              {'tag': 'c'},
            ],
          },
        ],
        'customRules': [
          {'id': 'r1'},
        ],
        'customRuleSets': [
          {'id': 'rs1'},
          {'id': 'rs2'},
        ],
      });
      final summary = BackupService.summarize(payload)!;
      expect(summary.subscriptionCount, 2);
      expect(summary.nodeCount, 3);
      expect(summary.ruleCount, 1);
      expect(summary.ruleSetCount, 2);
      expect(summary.exportedAt, DateTime(2026, 12, 23, 10));
      expect(BackupService.summarize('not json'), isNull);
    });

    test('content comparison ignores exportedAt ordering and timestamps', () {
      const a =
          '{"app":"routa","exportedAt":"2026-01-01T00:00:00.000","b":2,"a":{"y":1,"x":2}}';
      const b =
          '{"a":{"x":2,"y":1},"b":2,"exportedAt":"2026-02-02T00:00:00.000","app":"routa"}';
      const c =
          '{"app":"routa","exportedAt":"2026-02-02T00:00:00.000","b":3,"a":{"x":2,"y":1}}';
      expect(BackupService.backupContentEquals(a, b), isTrue);
      expect(BackupService.backupContentEquals(a, c), isFalse);
      expect(BackupService.backupContentEquals(a, 'not json'), isFalse);
    });
  });

  group('WebDAV client', () {
    late HttpServer server;
    late String? stored;
    late bool requireAuth;

    setUp(() async {
      stored = null;
      requireAuth = true;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        final auth = request.headers.value('authorization');
        final expected = 'Basic ${base64Encode(utf8.encode('alice:secret'))}';
        if (requireAuth && auth != expected) {
          request.response.statusCode = 401;
          await request.response.close();
          return;
        }
        if (request.uri.path == '/backup.json') {
          if (request.method == 'PROPFIND') {
            request.response.statusCode = stored == null ? 404 : 207;
            await request.response.close();
            return;
          }
          if (request.method == 'GET') {
            if (stored == null) {
              request.response.statusCode = 404;
            } else {
              request.response.headers.contentType = ContentType.json;
              request.response.write(stored!);
            }
            await request.response.close();
            return;
          }
          if (request.method == 'PUT') {
            stored = await utf8.decoder.bind(request).join();
            request.response.statusCode = 201;
            await request.response.close();
            return;
          }
        }
        request.response.statusCode = 404;
        await request.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('test, upload, download and auth failure', () async {
      final url = 'http://127.0.0.1:${server.port}/backup.json';
      final client = WebDavClient(
        WebDavConfig(url: url, username: 'alice', password: 'secret'),
      );
      await client.testConnection();
      expect(await client.download(), isNull);
      await client.upload('{"hello":"world"}');
      expect(stored, '{"hello":"world"}');
      expect(await client.download(), '{"hello":"world"}');

      final bad = WebDavClient(
        WebDavConfig(url: url, username: 'alice', password: 'wrong'),
      );
      await expectLater(
        bad.testConnection(),
        throwsA(
          isA<BackupException>().having((e) => e.code, 'code', 'auth_failed'),
        ),
      );
      await expectLater(
        bad.download(),
        throwsA(
          isA<BackupException>().having((e) => e.code, 'code', 'auth_failed'),
        ),
      );

      final invalid = WebDavClient(
        const WebDavConfig(url: 'ftp://example.com/x'),
      );
      await expectLater(
        invalid.testConnection(),
        throwsA(
          isA<BackupException>().having((e) => e.code, 'code', 'invalid_url'),
        ),
      );
    });

    test('localizeBackupError maps common codes', () {
      expect(
        localizeBackupError(BackupException('auth_failed'), true),
        contains('认证'),
      );
      expect(
        localizeBackupError(BackupException('http_507'), false),
        contains('507'),
      );
      expect(
        localizeBackupError(BackupException('lan_unavailable'), true),
        contains('重新发起'),
      );
    });
  });

  group('LAN share', () {
    test(
      'serves payload once, rejects wrong token and forwards fetch',
      () async {
        final session = await BackupService.startLanShare(
          payload: '{"app":"routa","exportedAt":"2026-12-23T10:00:00.000"}',
          bindAddress: InternetAddress.loopbackIPv4,
        );
        addTearDown(session.close);
        expect(session.url, contains('/routa/${session.token}'));

        final fetched = await BackupService.fetchLanBackup(session.url);
        expect(fetched, contains('"app":"routa"'));
        expect(session.fetched.value, isTrue);

        await expectLater(
          BackupService.fetchLanBackup(session.url),
          throwsA(
            isA<BackupException>().having(
              (e) => e.code,
              'code',
              'lan_unavailable',
            ),
          ),
        );

        final wrong = await http.get(
          Uri.parse(session.url.replaceFirst(session.token, 'deadbeef')),
        );
        expect(wrong.statusCode, 403);
      },
    );
  });
}
