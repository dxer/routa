import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// Shared proxy-aware HTTP client factory.
///
/// On Android, Routa excludes its own package from the VPN tunnel to avoid
/// routing loops. While connected, pointing self-requests (subscriptions,
/// rule-sets, app updates, connectivity checks) at the local mixed port lets
/// them follow the active proxy mode and routing rules instead of bypassing
/// the tunnel.
class ProxyHttp {
  ProxyHttp._();

  static int? _localProxyPort;

  /// Updates the active local mixed proxy port (`null` when disconnected).
  static void setLocalProxyPort(int? port) {
    if (port != null && port > 0 && port <= 65535) {
      _localProxyPort = port;
    } else {
      _localProxyPort = null;
    }
  }

  static int? get localProxyPort => _localProxyPort;

  /// Returns `true` for loopback, link-local, LAN IP literals and `.local`
  /// hosts so local WebDAV / share servers are never sent through a proxy.
  static bool isPrivateOrLocalHost(String host) {
    var h = host.trim().toLowerCase();
    if (h.isEmpty) return true;
    if (h.startsWith('[') && h.endsWith(']')) {
      h = h.substring(1, h.length - 1);
    }
    if (h == 'localhost' || h.endsWith('.local') || h == '::1') return true;
    final addr = InternetAddress.tryParse(h);
    if (addr == null) return false;
    if (addr.isLoopback || addr.isLinkLocal) return true;
    final raw = addr.rawAddress;
    if (addr.type == InternetAddressType.IPv4 && raw.length == 4) {
      final a = raw[0];
      final b = raw[1];
      if (a == 10 || a == 127) return true;
      if (a == 172 && b >= 16 && b <= 31) return true;
      if (a == 192 && b == 168) return true;
      if (a == 169 && b == 254) return true;
      return false;
    }
    if (addr.type == InternetAddressType.IPv6 && raw.length == 16) {
      // Unique local addresses (fc00::/7)
      return (raw[0] & 0xfe) == 0xfc;
    }
    return false;
  }

  /// Resolves the `HttpClient.findProxy` directive for [uri].
  static String findProxyForUri(Uri uri, {int? proxyPort}) {
    final effective = proxyPort ?? _localProxyPort;
    if (effective == null || effective <= 0 || effective > 65535) {
      return 'DIRECT';
    }
    if (isPrivateOrLocalHost(uri.host)) return 'DIRECT';
    return 'PROXY 127.0.0.1:$effective';
  }

  /// Creates a `dart:io` [HttpClient] routed via the active local mixed port.
  static HttpClient createIoClient({
    Duration? connectionTimeout,
    int? proxyPort,
  }) {
    final client = HttpClient();
    if (connectionTimeout != null) client.connectionTimeout = connectionTimeout;
    client.findProxy = (uri) => findProxyForUri(uri, proxyPort: proxyPort);
    return client;
  }

  /// Creates a `package:http` [http.Client] routed via the active local mixed port.
  static http.Client createClient({
    Duration? connectionTimeout,
    int? proxyPort,
  }) {
    return IOClient(
      createIoClient(
        connectionTimeout: connectionTimeout,
        proxyPort: proxyPort,
      ),
    );
  }
}
