import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Set<String> _placeholders(String text) => RegExp(
  r'\{([A-Za-z_][A-Za-z0-9_]*)\}',
).allMatches(text).map((m) => m.group(1)!).toSet();

void main() {
  test('all ARB catalogs match template keys and placeholders', () {
    final dir = Directory('lib/l10n');
    expect(dir.existsSync(), isTrue);
    final files = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.arb'))
        .toList()
      ..sort((a, b) => a.path.compareTo(b.path));
    expect(files.length, greaterThanOrEqualTo(2));
    final template = jsonDecode(
      File('lib/l10n/app_zh.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final templateKeys = template.keys
        .where((k) => !k.startsWith('@'))
        .toSet();
    for (final file in files) {
      final data = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final keys = data.keys.where((k) => !k.startsWith('@')).toSet();
      expect(
        keys.difference(templateKeys),
        isEmpty,
        reason: '${file.path} has keys missing from app_zh.arb',
      );
      expect(
        templateKeys.difference(keys),
        isEmpty,
        reason: '${file.path} is missing keys from app_zh.arb',
      );
      for (final key in templateKeys) {
        final expected = _placeholders(template[key].toString());
        final actual = _placeholders(data[key].toString());
        expect(
          actual,
          expected,
          reason: '${file.path} key "$key" placeholders differ',
        );
      }
    }
  });
}
