import 'package:flutter_test/flutter_test.dart';
import 'package:routa/app/widgets/routa_widgets.dart';
import 'package:routa/features/dashboard/dashboard_page.dart';

void main() {
  test('dashboardDialDiameter shrinks the dial only on short viewports', () {
    expect(dashboardDialDiameter(900), 176);
    expect(dashboardDialDiameter(740), 176);
    expect(dashboardDialDiameter(686), 176);
    expect(dashboardDialDiameter(660), 150);
    expect(dashboardDialDiameter(640), 130);
    expect(dashboardDialDiameter(400), 112);
    // Banners occupy vertical space, so the dial gives way before the card clips.
    expect(dashboardDialDiameter(680, bannerCount: 1), 112);
    expect(dashboardDialDiameter(760, bannerCount: 1), 176);
    // The node-card optimization hint row shares the same vertical budget.
    expect(dashboardDialDiameter(676, extraHintRow: true), 120);
    expect(dashboardDialDiameter(800, extraHintRow: true), 176);
  });

  test('dashboard optimization hint only shows for slow measured lines', () {
    expect(
      shouldShowOptimizeHint(connected: true, nodeCount: 2, latency: 180),
      isTrue,
    );
    expect(
      shouldShowOptimizeHint(connected: true, nodeCount: 2, latency: 179),
      isFalse,
    );
    expect(
      shouldShowOptimizeHint(connected: true, nodeCount: 2, latency: null),
      isFalse,
    );
    expect(
      shouldShowOptimizeHint(connected: true, nodeCount: 1, latency: 200),
      isFalse,
    );
    expect(
      shouldShowOptimizeHint(connected: false, nodeCount: 3, latency: 300),
      isFalse,
    );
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
