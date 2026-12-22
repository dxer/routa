import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/models/subscription.dart';
import 'package:routa/core/parser/subscription_parser.dart';

void main() {
  group('SubscriptionParser share links (VLESS, TUIC, etc.)', () {
    test('parses VLESS with REALITY, XHTTP, SplitHTTP, and encryption', () {
      const link =
          'vless://11111111-2222-3333-4444-555555555555@hk.example.com:443'
          '?encryption=mlkem768x25519plus.native.0rtt.key&security=reality'
          '&sni=www.example.com&fp=chrome&pbk=PUBKEY&sid=ab12'
          '&type=xhttp&host=cdn.example.com&path=%2Fxhttp&mode=auto'
          '#%F0%9F%87%AD%F0%9F%87%B0%20HK-XHTTP';
      final result = SubscriptionParser.parse(link);
      expect(result.ok, isTrue);
      expect(result.format, SubscriptionFormat.shareLinks);
      expect(result.nodes, hasLength(1));

      final node = result.nodes.first;
      expect(node.type, 'vless');
      expect(node.region.code, 'hk');
      expect(node.outbound['encryption'], startsWith('mlkem768x25519plus'));
      expect(node.outbound['tls']['reality']['enabled'], isTrue);
      expect(node.outbound['tls']['reality']['public_key'], 'PUBKEY');
      expect(node.outbound['transport']['type'], 'xhttp');
      expect(node.outbound['transport']['path'], '/xhttp');
      expect(node.displayBadge(), 'VLESS · XHTTP');
      expect(node.displayTags(), containsAll(['REALITY', 'XHTTP', 'ENC']));

      // Also infer REALITY when security is omitted but pbk is present, and alias splithttp -> xhttp.
      const inferred =
          'vless://11111111-2222-3333-4444-555555555555@jp.example.com:443'
          '?pbk=PUBKEY2&server_name=sni.example.com&type=splithttp&path=%2Fsp#JP-Inferred';
      final r2 = SubscriptionParser.parse(inferred);
      expect(r2.nodes.single.outbound['tls']['reality']['enabled'], isTrue);
      expect(r2.nodes.single.outbound['tls']['server_name'], 'sni.example.com');
      expect(r2.nodes.single.outbound['transport']['type'], 'xhttp');
    });

    test('parses TUIC with congestion_control, udp_relay_mode, reduce_rtt, and disable_sni', () {
      const link =
          'tuic://uuid-123:secret@kr.example.com:8443'
          '?congestion-controller=bbr&udp-relay-mode=quic&reduce_rtt=1&disable_sni=1'
          '&alpn=h3&allow_insecure=1&server_name=kr.sni.example.com#🇰🇷 KR-TUIC';
      final result = SubscriptionParser.parse(link);
      expect(result.ok, isTrue);
      expect(result.format, SubscriptionFormat.shareLinks);
      final out = result.nodes.single.outbound;
      expect(out['type'], 'tuic');
      expect(out['uuid'], 'uuid-123');
      expect(out['password'], 'secret');
      expect(out['congestion_control'], 'bbr');
      expect(out['udp_relay_mode'], 'quic');
      expect(out['zero_rtt_handshake'], isTrue);
      expect(out['tls']['server_name'], 'kr.sni.example.com');
      expect(out['tls']['alpn'], ['h3']);
      expect(out['tls']['insecure'], isTrue);
      expect(out['tls']['disable_sni'], isTrue);
    });

    test('parses VMess, Trojan, SS, Hysteria2, TUIC, AnyTLS, SOCKS5', () {
      final vmessJson = base64Encode(utf8.encode(jsonEncode({
        'ps': '🇯🇵 JP-VMess',
        'add': 'jp.example.com',
        'port': '443',
        'id': '11111111-2222-3333-4444-555555555555',
        'aid': '0',
        'net': 'ws',
        'host': 'ws.example.com',
        'path': '/ws',
        'tls': 'tls',
      })));
      final ssUser = base64Url.encode(utf8.encode('aes-256-gcm:secretpass')).replaceAll('=', '');

      final payload = [
        'vmess://$vmessJson',
        'trojan://pass123@us.example.com:443?sni=us.example.com#🇺🇸 US-Trojan',
        'ss://$ssUser@sg.example.com:8388#🇸🇬 SG-SS',
        'hy2://hy2pass@tw.example.com:443?sni=tw.example.com&obfs=salamander&obfs-password=obf#🇹🇼 TW-HY2',
        'tuic://uuid:pass@kr.example.com:443?congestion_control=bbr#🇰🇷 KR-TUIC',
        'anytls://anypass@gb.example.com:443?sni=gb.example.com#🇬🇧 UK-AnyTLS',
        'socks5://user:pass@de.example.com:1080#🇩🇪 DE-Socks',
      ].join('\n');

      final result = SubscriptionParser.parse(payload);
      expect(result.nodes.map((n) => n.type).toList(), [
        'vmess',
        'trojan',
        'shadowsocks',
        'hysteria2',
        'tuic',
        'anytls',
        'socks',
      ]);
      expect(result.nodes[0].region.code, 'jp');
      expect(result.nodes[1].region.code, 'us');
      expect(result.nodes[2].region.code, 'sg');
      expect(result.nodes[3].region.code, 'tw');
      expect(result.nodes[4].region.code, 'kr');
      expect(result.nodes[5].region.code, 'gb');
      expect(result.nodes[6].region.code, 'de');
    });
  });

  group('SubscriptionParser Base64', () {
    test('decodes base64-wrapped link list and skips SSR with warning', () {
      final raw = [
        'trojan://p@a.example.com:443#Node-A',
        'ssr://ignored',
      ].join('\n');
      final encoded = base64Encode(utf8.encode(raw));
      final result = SubscriptionParser.parse(encoded);
      expect(result.format, SubscriptionFormat.base64);
      expect(result.isBase64, isTrue);
      expect(result.nodes, hasLength(1));
      expect(result.nodes.first.name, 'Node-A');
      expect(result.warnings.join(' '), contains('SSR'));
    });

    test('decodes double-encoded base64 and base64-wrapped sing-box outbounds', () {
      final outbounds = jsonEncode([
        {'type': 'vless', 'tag': 'HK-B64', 'server': 'hk.example.com', 'server_port': 443, 'uuid': 'u1'},
      ]);
      final once = base64Encode(utf8.encode(outbounds));
      final r1 = SubscriptionParser.parse(once);
      expect(r1.isBase64, isTrue);
      expect(r1.format, SubscriptionFormat.singboxOutbounds);
      expect(r1.nodes.single.name, 'HK-B64');

      final twice = base64Encode(utf8.encode(base64Encode(utf8.encode('tuic://u:p@jp.example.com:443#JP-B64x2'))));
      final r2 = SubscriptionParser.parse(twice);
      expect(r2.isBase64, isTrue);
      expect(r2.format, SubscriptionFormat.base64);
      expect(r2.nodes.single.name, 'JP-B64x2');
    });
  });

  group('SubscriptionParser sing-box & sing-box outbounds', () {
    test('parses full sing-box config with outbounds, endpoints, and http outbound', () {
      final raw = jsonEncode({
        'log': {'level': 'warn'},
        'inbounds': [{'type': 'mixed', 'listen_port': 7890}],
        'outbounds': [
          {'type': 'direct', 'tag': 'direct'},
          {'type': 'http', 'tag': 'Corp HTTP', 'server': 'proxy.corp.local', 'server_port': 8080},
          {'type': 'anytls', 'tag': 'JP AnyTLS', 'server': 'jp.example.com', 'server_port': 443, 'password': 'pw'},
        ],
        'endpoints': [
          {'type': 'wireguard', 'tag': 'US WG EP', 'address': ['172.16.0.2/32'], 'private_key': 'pk'},
        ],
      });
      final result = SubscriptionParser.parse(raw);
      expect(result.format, SubscriptionFormat.singbox);
      expect(result.nodes.map((n) => n.name).toList(), ['Corp HTTP', 'JP AnyTLS', 'US WG EP']);
    });

    test('parses bare sing-box outbounds array and single outbound object', () {
      final arrayPayload = jsonEncode([
        {'type': 'vless', 'tag': 'HK-Array', 'server': 'hk.example.com', 'server_port': 443, 'uuid': 'u'},
        {'type': 'tuic', 'tag': 'SG-Array', 'server': 'sg.example.com', 'server_port': 8443, 'uuid': 'u', 'password': 'p'},
      ]);
      final rArray = SubscriptionParser.parse(arrayPayload);
      expect(rArray.format, SubscriptionFormat.singboxOutbounds);
      expect(rArray.nodes.map((n) => n.name).toList(), ['HK-Array', 'SG-Array']);

      final singlePayload = jsonEncode({
        'type': 'vless',
        'tag': 'JP-Single',
        'server': 'jp.example.com',
        'server_port': 443,
        'uuid': 'u',
      });
      final rSingle = SubscriptionParser.parse(singlePayload);
      expect(rSingle.format, SubscriptionFormat.singboxOutbounds);
      expect(rSingle.nodes.single.name, 'JP-Single');
    });
  });

  group('SubscriptionParser Clash & Clash Provider', () {
    test('parses full Clash YAML including WireGuard, XHTTP, and string ports', () {
      const yaml = '''
mode: rule
proxies:
  - name: "🇭🇰 HK Clash XHTTP"
    type: vless
    server: hk.example.com
    port: "443"
    uuid: 11111111-2222-3333-4444-555555555555
    tls: true
    network: xhttp
    xhttp-opts:
      path: /xh
      host: cdn.example.com
      mode: packet-up
  - name: "🇺🇸 US WG"
    type: wireguard
    server: wg.example.com
    port: 51820
    ip: 10.0.0.2
    private-key: priv
    public-key: pub
    mtu: 1420
''';
      final result = SubscriptionParser.parse(yaml);
      expect(result.format, SubscriptionFormat.clash);
      expect(result.nodes, hasLength(2));
      expect(result.nodes[0].port, 443);
      expect(result.nodes[0].outbound['transport']['type'], 'xhttp');
      expect(result.nodes[0].outbound['transport']['mode'], 'packet-up');
      expect(result.nodes[1].type, 'wireguard');
      expect(result.nodes[1].outbound['local_address'], ['10.0.0.2/32']);
    });

    test('parses Clash proxy-providers with remote URLs, overrides, and inline payload', () {
      const yaml = '''
proxy-providers:
  airport-a:
    type: http
    url: https://provider.example.com/clash.yaml
    override:
      additional-prefix: "[A] "
      additional-suffix: " VIP"
  inline-b:
    type: inline
    payload:
      - name: "SG-Inline"
        type: trojan
        server: sg.example.com
        port: 443
        password: pw
''';
      final result = SubscriptionParser.parse(yaml);
      expect(result.format, SubscriptionFormat.clashProvider);
      expect(result.hasRemoteProviders, isTrue);
      expect(result.providerRefs, hasLength(1));
      expect(result.providerRefs.single.url, 'https://provider.example.com/clash.yaml');
      expect(result.providerRefs.single.prefix, '[A] ');
      expect(result.providerRefs.single.suffix, ' VIP');
      expect(result.nodes.single.name, 'SG-Inline');
    });

    test('parses bare YAML proxy list returned by Clash providers', () {
      const yaml = '''
- name: "TW-Bare"
  type: ss
  server: tw.example.com
  port: 8388
  cipher: aes-256-gcm
  password: pw
''';
      final result = SubscriptionParser.parse(yaml);
      expect(result.format, SubscriptionFormat.clashProvider);
      expect(result.nodes.single.name, 'TW-Bare');
    });
  });

  group('SubscriptionParser extended share link protocols', () {
    test('parses wireguard:// with keys, addresses, mtu, reserved, preshared key', () {
      const link =
          'wireguard://priv-key@wg.example.com:51820?publickey=pub-key&address=10.0.0.2/32,fd00::2/128'
          '&mtu=1420&reserved=1,2,3&presharedkey=psk#%F0%9F%87%BA%F0%9F%87%B8%20US%20WG';
      final r = SubscriptionParser.parse(link);
      expect(r.ok, isTrue);
      final node = r.nodes.single;
      expect(node.type, 'wireguard');
      expect(node.region.code, 'us');
      final out = node.outbound;
      expect(out['server'], 'wg.example.com');
      expect(out['server_port'], 51820);
      expect(out['private_key'], 'priv-key');
      expect(out['peer_public_key'], 'pub-key');
      expect(out['pre_shared_key'], 'psk');
      expect(out['local_address'], ['10.0.0.2/32', 'fd00::2/128']);
      expect(out['mtu'], 1420);
      expect(out['reserved'], [1, 2, 3]);

      // wg:// alias and query-supplied keys / bare IP address normalization.
      const alias = 'wg://wg2.example.com:51820?private_key=pk&public_key=pub&address=172.16.0.9#WG2';
      final r2 = SubscriptionParser.parse(alias);
      expect(r2.nodes.single.type, 'wireguard');
      expect(r2.nodes.single.outbound['local_address'], ['172.16.0.9/32']);
    });

    test('parses mierus:// with repeated port/protocol bindings', () {
      const link =
          'mierus://alice:secret@jp.example.com?port=2012-2022&protocol=TCP&port=2027&protocol=UDP'
          '&multiplexing=MULTIPLEXING_HIGH&handshake-mode=HANDSHAKE_NO_WAIT#JP%20Mieru';
      final r = SubscriptionParser.parse(link);
      expect(r.ok, isTrue);
      final node = r.nodes.single;
      expect(node.type, 'mieru');
      expect(node.name, 'JP Mieru');
      final out = node.outbound;
      expect(out['server'], 'jp.example.com');
      expect(out['portBindings'], [
        {'protocol': 'TCP', 'portRange': '2012-2022'},
        {'protocol': 'UDP', 'port': 2027},
      ]);
      expect(out['server_port'], 2012);
      expect(out['username'], 'alice');
      expect(out['password'], 'secret');
      expect(out['multiplexing'], 'MULTIPLEXING_HIGH');
      expect(out['handshake_mode'], 'HANDSHAKE_NO_WAIT');
      expect(node.port, 2012);
    });

    test('parses juicity:// with congestion control, pins, and TLS', () {
      const link =
          'juicity://uuid-1:pass@us.example.com:443?congestion_control=bbr&sni=us.sni.example.com'
          '&allow_insecure=1&pinned_certchain_sha256=AAAA,BBBB&alpn=h3&underlay=1#US%20Juicity';
      final r = SubscriptionParser.parse(link);
      final out = r.nodes.single.outbound;
      expect(out['type'], 'juicity');
      expect(out['uuid'], 'uuid-1');
      expect(out['password'], 'pass');
      expect(out['congestion_control'], 'bbr');
      expect(out['underlay'], true);
      expect(out['pinned_certchain_sha256'], ['AAAA', 'BBBB']);
      expect(out['tls']['server_name'], 'us.sni.example.com');
      expect(out['tls']['alpn'], ['h3']);
      // Pinned certificate must keep the connection secure even with allow_insecure=1.
      expect(out['tls'].containsKey('insecure'), isFalse);
    });

    test('parses tt:// TrustTunnel deep link (base64url TLV)', () {
      List<int> entry(int tag, List<int> value) => [tag, value.length, ...value];
      final bytes = <int>[
        ...entry(0x01, utf8.encode('vpn.example.com')),
        ...entry(0x02, utf8.encode('1.2.3.4:443')),
        ...entry(0x03, utf8.encode('cdn.example.org')),
        ...entry(0x05, utf8.encode('premium')),
        ...entry(0x06, utf8.encode('s3cret')),
        ...entry(0x09, [2]),
        ...entry(0x0C, utf8.encode('My TrustTunnel')),
      ];
      final payload = base64Url.encode(bytes).replaceAll('=', '');
      final r = SubscriptionParser.parse('tt://?$payload');
      expect(r.ok, isTrue);
      final node = r.nodes.single;
      expect(node.type, 'trusttunnel');
      expect(node.name, 'My TrustTunnel');
      expect(node.outbound['server'], '1.2.3.4');
      expect(node.outbound['server_port'], 443);
      expect(node.outbound['username'], 'premium');
      expect(node.outbound['password'], 's3cret');
      expect(node.outbound['quic'], true);
      expect(node.outbound['tls']['enabled'], true);
      expect(node.outbound['tls']['server_name'], 'cdn.example.org');
      expect((node.outbound['tls'] as Map).containsKey('utls'), isFalse);
    });

    test('parses http/https proxy links and skips plain web URLs', () {
      final payload = [
        'http://user:pass@proxy.example.com:8080#Corp%20HTTP',
        'https://proxy2.example.com:443#TLS%20HTTP',
        'https://example.com/some/path',
      ].join('\n');
      final r = SubscriptionParser.parse(payload);
      expect(r.nodes, hasLength(2));
      expect(r.nodes[0].type, 'http');
      expect(r.nodes[0].outbound['username'], 'user');
      expect(r.nodes[0].outbound['password'], 'pass');
      expect(r.nodes[0].outbound.containsKey('tls'), isFalse);
      expect(r.nodes[1].type, 'http');
      expect(r.nodes[1].outbound['tls']['enabled'], true);
      expect(r.warnings.join(' '), contains('skipped web URL'));
    });

    test('parses VLESS spx and Shadowsocks plugin parameters', () {
      const vless =
          'vless://11111111-2222-3333-4444-555555555555@hk.example.com:443?security=reality'
          '&pbk=KEY&sid=ab&spx=%2Fspider%3Fx%3D1&sni=www.example.com#VLESS-SPX';
      final r = SubscriptionParser.parse(vless);
      expect(r.nodes.single.outbound['tls']['reality']['spx'], '/spider?x=1');

      final user = base64Url.encode(utf8.encode('aes-256-gcm:secret')).replaceAll('=', '');
      final ss = 'ss://$user@sg.example.com:8388'
          '?plugin=${Uri.encodeComponent('simple-obfs;obfs=http;obfs-host=cdn.example.com')}&uot=1#SS-Plugin';
      final r2 = SubscriptionParser.parse(ss);
      final out = r2.nodes.single.outbound;
      expect(out['type'], 'shadowsocks');
      expect(out['plugin'], 'obfs-local');
      expect(out['plugin_opts'], 'obfs=http;obfs-host=cdn.example.com');
      expect(out['udp_over_tcp'], true);
    });
  });

  test('SubscriptionTraffic parses subscription-userinfo header', () {
    final t = SubscriptionTraffic.tryParseHeader('upload=100; download=400; total=1000; expire=1800000000');
    expect(t, isNotNull);
    expect(t!.used, 500);
    expect(t.ratio, closeTo(0.5, 0.001));
    expect(t.expire, 1800000000);
  });
}
