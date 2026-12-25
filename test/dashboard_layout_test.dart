import 'package:flutter_test/flutter_test.dart';
import 'package:routa/app/theme/routa_theme.dart';
import 'package:routa/app/widgets/routa_widgets.dart';
import 'package:routa/features/dashboard/dashboard_page.dart';

void main() {
  test('splitSpeedParts separates numeric readout and unit', () {
    expect(splitSpeedParts(0), (number: '0', unit: 'B/s'));
    expect(splitSpeedParts(1536), (number: '1.5', unit: 'KB/s'));
    expect(splitSpeedParts(12 * 1024 * 1024 + 409600), (
      number: '12.4',
      unit: 'MB/s',
    ));
  });

  test('accentContainer stays tonal in light and dark themes', () {
    final light = RoutaPalette.light(RoutaPalette.googleBlue).accentContainer;
    final dark = RoutaPalette.dark(RoutaPalette.googleBlue).accentContainer;
    expect(light.computeLuminance(), greaterThan(0.65));
    expect(dark.computeLuminance(), lessThan(0.10));
  });

  test('stripLeadingFlag avoids duplicate flags on node names', () {
    expect(stripLeadingFlag('🇺🇸 colo3 tuic'), 'colo3 tuic');
    expect(stripLeadingFlag('🇭🇰香港01'), '香港01');
    expect(stripLeadingFlag('Tokyo 01'), 'Tokyo 01');
    expect(stripLeadingFlag('🇺🇸'), '🇺🇸');
  });

  test('formatDurationHms always renders a fixed HH:MM:SS clock', () {
    expect(formatDurationHms(Duration.zero), '00:00:00');
    expect(
      formatDurationHms(const Duration(minutes: 16, seconds: 50)),
      '00:16:50',
    );
    expect(
      formatDurationHms(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '01:02:03',
    );
  });
}
