import 'package:flutter_test/flutter_test.dart';
import 'package:routa/features/dashboard/dashboard_page.dart';

void main() {
  test('dashboardDialDiameter shrinks the dial only on short viewports', () {
    expect(dashboardDialDiameter(900), 168);
    expect(dashboardDialDiameter(740), 168);
    expect(dashboardDialDiameter(692), 168);
    expect(dashboardDialDiameter(680), 168);
    expect(dashboardDialDiameter(660), 152);
    expect(dashboardDialDiameter(640), 132);
    expect(dashboardDialDiameter(400), 112);
    // Banners occupy vertical space, so the dial gives way before the card clips.
    expect(dashboardDialDiameter(680, bannerCount: 1), 112);
    expect(dashboardDialDiameter(760, bannerCount: 1), 168);
  });
}
