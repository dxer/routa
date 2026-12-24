import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/utils/crash_log.dart';

void main() {
  test('CrashLog records redacted entries and trims oversized files', () {
    final dir = Directory.systemTemp.createTempSync('routa_crash_log_test_');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final log = CrashLog.forFile(File('${dir.path}/crash.log'));

    log.record(
      'flutter',
      'failed with Bearer abc123 token=xyz789&password=secret',
      StackTrace.current,
    );
    final tail = log.readTail();
    expect(tail, contains('[flutter]'));
    expect(tail, contains('Bearer [redacted]'));
    expect(tail, contains('token=[redacted]'));
    expect(tail, contains('password=[redacted]'));
    expect(tail, isNot(contains('abc123')));
    expect(tail, isNot(contains('xyz789')));
    expect(tail, isNot(contains('secret')));

    expect(
      CrashLog.redact(
        'GET https://user:pass@sub.example.com:8443/api/v1/sub/AbC123?flag=topsecret&key=xyz789 failed',
      ),
      'GET https://sub.example.com:8443/[redacted] failed',
    );
    final redacted = CrashLog.redact(
      'POST http://admin:pw@host.example/path?subscription=abc123 api_key=k999',
    );
    expect(redacted, isNot(contains('admin')));
    expect(redacted, isNot(contains('pw@')));
    expect(redacted, isNot(contains('abc123')));
    expect(redacted, isNot(contains('k999')));
    expect(redacted, contains('http://host.example/[redacted]'));

    // Oversized files trim back down instead of growing without bound.
    log.file.writeAsStringSync('x' * (CrashLog.maxFileBytes + 4096));
    log.record('platform', 'boom');
    expect(log.file.lengthSync(), lessThan(CrashLog.maxFileBytes));
    expect(log.readTail(maxChars: 200), contains('boom'));
  });
}
