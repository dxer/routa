import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/engine/android_vpn_channel.dart';
import 'package:routa/core/utils/port_utils.dart';

void main() {
  test('keeps a free preferred loopback port', () async {
    final probe = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = probe.port;
    await probe.close();
    expect(await pickAvailableLoopbackPort(port), port);
  });

  test('falls back to a free port when the preferred loopback port is occupied', () async {
    final occupied = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => occupied.close());
    final picked = await pickAvailableLoopbackPort(occupied.port);
    expect(picked, isNot(occupied.port));
    expect(picked, inInclusiveRange(1024, 65535));
    expect(await isLoopbackPortAvailable(picked), isTrue);
  });

  test('rewrites only the Clash API controller port', () {
    const source = '{"experimental":{"clash_api":{"external_controller":"127.0.0.1:9090","secret":"s"}},"outbounds":[{"tag":"direct"}]}';
    final patched = withClashApiPort(source, 34567);
    final decoded = jsonDecode(patched) as Map<String, dynamic>;
    final api = (decoded['experimental'] as Map)['clash_api'] as Map;
    expect(api['external_controller'], '127.0.0.1:34567');
    expect(api['secret'], 's');
    expect((decoded['outbounds'] as List).single['tag'], 'direct');
    expect(withClashApiPort('not-json', 12345), 'not-json');
    expect(withClashApiPort('{"outbounds":[]}', 12345), '{"outbounds":[]}');
  });

  test('Android status carries the actual Clash API port', () {
    final status = AndroidVpnStatus.fromMap({
      'status': 'connected',
      'clashApiPort': 41234,
    });
    expect(status.clashApiPort, 41234);
    expect(status.status, 'connected');
  });

  test('only active native statuses contribute a Clash API port', () {
    expect(
      activeNativeClashPort(
        const AndroidVpnStatus(status: 'connected', clashApiPort: 41234),
      ),
      41234,
    );
    for (final status in ['connecting', 'disconnected', 'disconnecting', 'error']) {
      expect(
        activeNativeClashPort(
          AndroidVpnStatus(status: status, clashApiPort: 41234),
        ),
        isNull,
        reason: status,
      );
    }
    expect(
      activeNativeClashPort(
        const AndroidVpnStatus(status: 'connected', clashApiPort: 80),
      ),
      isNull,
    );
    expect(
      activeNativeClashPort(const AndroidVpnStatus(status: 'connected')),
      isNull,
    );
  });
}
