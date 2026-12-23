import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/routing/catalogs.dart';
import 'package:routa/core/routing/rule_set_manager.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled default rule sets seed offline on first launch', () async {
    final temp = Directory.systemTemp.createTempSync('routa_rs_seed_');
    addTearDown(() {
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });
    final manager = RuleSetManager(temp);
    final seeded = await manager.seedBundledDefaults();
    expect(seeded, RuleSetCatalog.entries.length);
    for (final entry in RuleSetCatalog.entries) {
      expect(manager.isAvailable(entry.id), isTrue, reason: entry.id);
    }
    expect(await manager.seedBundledDefaults(), 0);
  });
}
