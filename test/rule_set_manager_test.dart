import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/models/routing.dart';
import 'package:routa/core/routing/rule_set_manager.dart';

void main() {
  test('RuleSetManager streams binary rule sets to disk', () async {
    final temp = Directory.systemTemp.createTempSync('routa_rs_test_');
    addTearDown(() {
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final body = Uint8List.fromList([
      0x53,
      0x52,
      0x53,
      0x00,
      ...List<int>.filled(120, 0x2a),
    ]);
    server.listen((request) async {
      request.response.headers.contentType = ContentType.binary;
      request.response.add(body);
      await request.response.close();
    });

    final manager = RuleSetManager(temp);
    final result = await manager.updateAll(
      only: {'rs_test'},
      customRuleSets: [
        CustomRuleSet(
          id: 'rs_test',
          name: 'Test',
          url: 'http://127.0.0.1:${server.port}/test.srs',
        ),
      ],
    );

    expect(result.failed, isEmpty);
    expect(result.downloaded, contains('rs_test'));
    final file = manager.fileFor('rs_test');
    expect(file.existsSync(), isTrue);
    expect(file.readAsBytesSync(), body);
    expect(File('${file.path}.tmp').existsSync(), isFalse);
  });

  test('RuleSetManager rejects HTML and leaves no files behind', () async {
    final temp = Directory.systemTemp.createTempSync('routa_rs_html_');
    addTearDown(() {
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response.headers.contentType = ContentType.html;
      request.response.write('<html><body>blocked</body></html>');
      await request.response.close();
    });

    final manager = RuleSetManager(temp);
    final result = await manager.updateAll(
      only: {'rs_html'},
      customRuleSets: [
        CustomRuleSet(
          id: 'rs_html',
          name: 'Blocked',
          url: 'http://127.0.0.1:${server.port}/blocked.srs',
        ),
      ],
    );

    expect(result.downloaded, isEmpty);
    expect(result.failed, contains('rs_html'));
    expect(manager.fileFor('rs_html').existsSync(), isFalse);
    expect(
      File('${manager.fileFor('rs_html').path}.tmp').existsSync(),
      isFalse,
    );
  });
}
