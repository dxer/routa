import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/models/app_settings.dart';
import 'package:routa/core/update/update_controller.dart';
import 'package:routa/core/update/update_service.dart';

const _sha = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

void main() {
  group('Update manifest parsing', () {
    test('GitHub release JSON picks the arm64 APK and digest', () {
      final info = UpdateService.parseManifest({
        'tag_name': 'v1.2.0',
        'body': 'Fixes and improvements',
        'html_url': 'https://github.com/example/routa/releases/tag/v1.2.0',
        'assets': [
          {
            'name': 'routa-1.2.0-windows.zip',
            'browser_download_url': 'https://example.com/routa-windows.zip',
            'size': 1000,
          },
          {
            'name': 'routa-1.2.0-universal.apk',
            'browser_download_url': 'https://example.com/routa-universal.apk',
            'size': 45000000,
          },
          {
            'name': 'routa-1.2.0-arm64.apk',
            'browser_download_url': 'https://example.com/routa-arm64.apk',
            'size': 44000000,
            'digest': 'sha256:$_sha',
          },
        ],
      });
      expect(info.version, '1.2.0');
      expect(info.notes, 'Fixes and improvements');
      expect(info.assetUrl, 'https://example.com/routa-arm64.apk');
      expect(info.assetName, 'routa-1.2.0-arm64.apk');
      expect(info.sizeBytes, 44000000);
      expect(info.sha256, _sha);
      expect(info.pageUrl, 'https://github.com/example/routa/releases/tag/v1.2.0');
    });

    test('generic manifest JSON is supported', () {
      final info = UpdateService.parseManifest({
        'version': 'v1.1.0',
        'versionCode': '2',
        'notes': 'hello',
        'apkUrl': 'https://example.com/routa.apk',
        'sha256': 'SHA256:${'B' * 64}',
        'pageUrl': 'https://example.com/download',
      });
      expect(info.version, '1.1.0');
      expect(info.versionCode, 2);
      expect(info.assetUrl, 'https://example.com/routa.apk');
      expect(info.sha256, 'b' * 64);
      expect(info.pageUrl, 'https://example.com/download');
    });

    test('manifest without a version is rejected', () {
      expect(
        () => UpdateService.parseManifest(const {'notes': 'nothing'}),
        throwsA(isA<UpdateException>()),
      );
    });

    test('version comparison and update detection', () {
      expect(UpdateService.compareVersions('1.10.0', '1.9.9'), greaterThan(0));
      expect(UpdateService.compareVersions('v1.0.0', '1.0.0'), 0);
      expect(UpdateService.compareVersions('1.0.0-beta', '1.0.0'), lessThan(0));

      const current = AppVersion(name: '1.0.0', code: 1);
      expect(
        UpdateService.isNewer(const UpdateInfo(version: '1.1.0', versionCode: 2), current),
        isTrue,
      );
      expect(
        UpdateService.isNewer(const UpdateInfo(version: '1.1.0'), current),
        isTrue,
      );
      expect(
        UpdateService.isNewer(const UpdateInfo(version: '1.0.0', versionCode: 1), current),
        isFalse,
      );
      expect(
        UpdateService.isNewer(const UpdateInfo(version: '0.9.9', versionCode: 1), current),
        isFalse,
      );
    });
  });

  group('Update feed fetching and download', () {
    late HttpServer server;
    late String mode;

    setUp(() async {
      mode = 'ok';
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        if (request.uri.path == '/feed') {
          if (mode == '500') {
            request.response.statusCode = 500;
            await request.response.close();
            return;
          }
          if (mode == 'badjson') {
            request.response.write('not json');
            await request.response.close();
            return;
          }
          request.response.headers.contentType = ContentType.json;
          request.response.write(jsonEncode({
            'version': '2.0.0',
            'notes': 'big update',
            'apkUrl': 'http://127.0.0.1:${server.port}/app.apk',
            'pageUrl': 'http://127.0.0.1:${server.port}/release',
          }));
          await request.response.close();
          return;
        }
        if (request.uri.path == '/app.apk') {
          if (mode == 'apk500') {
            request.response.statusCode = 500;
            await request.response.close();
            return;
          }
          final bytes = List<int>.generate(64 * 1024, (i) => i % 251);
          request.response.headers.contentType = ContentType.binary;
          request.response.contentLength = bytes.length;
          request.response.add(bytes);
          await request.response.close();
          return;
        }
        request.response.statusCode = 404;
        await request.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('fetchLatest parses a live JSON manifest', () async {
      final info = await UpdateService.fetchLatest('http://127.0.0.1:${server.port}/feed');
      expect(info.version, '2.0.0');
      expect(info.notes, 'big update');
      expect(info.assetUrl, 'http://127.0.0.1:${server.port}/app.apk');
      expect(info.pageUrl, 'http://127.0.0.1:${server.port}/release');
    });

    test('fetchLatest maps HTTP and parse failures', () async {
      mode = '500';
      await expectLater(
        UpdateService.fetchLatest('http://127.0.0.1:${server.port}/feed'),
        throwsA(isA<UpdateException>().having((e) => e.code, 'code', 'http_500')),
      );
      mode = 'badjson';
      await expectLater(
        UpdateService.fetchLatest('http://127.0.0.1:${server.port}/feed'),
        throwsA(isA<UpdateException>().having((e) => e.code, 'code', 'invalid_manifest')),
      );
      await expectLater(
        UpdateService.fetchLatest('ftp://example.com/feed'),
        throwsA(isA<UpdateException>().having((e) => e.code, 'code', 'invalid_url')),
      );
    });

    test('downloadApk streams to disk and reports progress', () async {
      final dir = Directory.systemTemp.createTempSync('routa_update_download_');
      addTearDown(() {
        try {
          if (dir.existsSync()) dir.deleteSync(recursive: true);
        } catch (_) {}
      });
      final dest = File('${dir.path}/update.apk');
      var updates = 0;
      int? lastReceived;
      await UpdateService.downloadApk(
        url: 'http://127.0.0.1:${server.port}/app.apk',
        dest: dest,
        onProgress: (received, total) {
          updates++;
          lastReceived = received;
        },
      );
      final expected = Uint8List.fromList(List<int>.generate(64 * 1024, (i) => i % 251));
      expect(dest.existsSync(), isTrue);
      expect(dest.readAsBytesSync(), expected);
      expect(updates, greaterThan(0));
      expect(lastReceived, expected.length);
      expect(File('${dest.path}.part').existsSync(), isFalse);
    });

    test('downloadApk cleans up on cancel and HTTP errors', () async {
      final dir = Directory.systemTemp.createTempSync('routa_update_download_err_');
      addTearDown(() {
        try {
          if (dir.existsSync()) dir.deleteSync(recursive: true);
        } catch (_) {}
      });
      final dest = File('${dir.path}/update.apk');
      await expectLater(
        UpdateService.downloadApk(
          url: 'http://127.0.0.1:${server.port}/app.apk',
          dest: dest,
          onProgress: (_, _) {},
          isCancelled: () => true,
        ),
        throwsA(isA<UpdateException>().having((e) => e.code, 'code', 'cancelled')),
      );
      expect(dest.existsSync(), isFalse);
      expect(File('${dest.path}.part').existsSync(), isFalse);

      mode = 'apk500';
      await expectLater(
        UpdateService.downloadApk(
          url: 'http://127.0.0.1:${server.port}/app.apk',
          dest: dest,
          onProgress: (_, _) {},
        ),
        throwsA(isA<UpdateException>().having((e) => e.code, 'code', 'http_500')),
      );
      expect(dest.existsSync(), isFalse);
    });
  });

  group('Update settings and errors', () {
    test('AppSettings persists update preferences', () {
      const settings = AppSettings(
        updateFeedUrl: 'https://example.com/latest.json',
        autoCheckUpdate: false,
        dismissedUpdateVersion: '2.0.0',
        lastUpdateCheckEpochMs: 123456789,
      );
      final decoded = AppSettings.fromJson(settings.toJson());
      expect(decoded.updateFeedUrl, 'https://example.com/latest.json');
      expect(decoded.autoCheckUpdate, isFalse);
      expect(decoded.dismissedUpdateVersion, '2.0.0');
      expect(decoded.lastUpdateCheckEpochMs, 123456789);
      expect(AppSettings.fromJson(const {}).autoCheckUpdate, isTrue);
    });

    test('known update errors are localized', () {
      expect(localizeUpdateError('http_404', true), contains('404'));
      expect(localizeUpdateError('signature_mismatch', true), contains('签名'));
      expect(localizeUpdateError('sha256_mismatch', false), contains('checksum'));
      expect(localizeUpdateError('feed_not_configured', false), contains('feed'));
    });
  });
}
