import 'dart:convert';
import 'dart:io';

/// Whether [port] on the IPv4 loopback is free to bind.
///
/// On Android loopback connects are not a reliable probe (recent Android
/// versions drop cross-app/profile loopback connections), so availability is
/// checked by listening, the same way the core binds its controller.
Future<bool> isLoopbackPortAvailable(int port) async {
  if (port <= 0 || port > 65535) return false;
  try {
    final socket = await ServerSocket.bind(
      InternetAddress.loopbackIPv4,
      port,
    );
    await socket.close();
    return true;
  } on SocketException {
    return false;
  } on OSError {
    return false;
  }
}

/// Returns [preferred] when it is bindable on the IPv4 loopback, otherwise a
/// free port chosen by the OS. Falls back to [preferred] only when even the
/// ephemeral bind fails, leaving the core's own bind error visible.
Future<int> pickAvailableLoopbackPort(int preferred) async {
  if (await isLoopbackPortAvailable(preferred)) return preferred;
  try {
    final socket = await ServerSocket.bind(
      InternetAddress.loopbackIPv4,
      0,
    );
    final port = socket.port;
    await socket.close();
    return port;
  } on SocketException {
    return preferred;
  } on OSError {
    return preferred;
  }
}

/// Rewrites the compiled config's Clash API listener to [port] while keeping
/// every other field untouched. Returns the original text when the config is
/// not valid JSON or has no `experimental.clash_api.external_controller`.
String withClashApiPort(String configJson, int port) {
  if (port <= 0 || port > 65535) return configJson;
  try {
    final decoded = jsonDecode(configJson);
    if (decoded is! Map) return configJson;
    final root = Map<String, dynamic>.from(decoded);
    final experimentalRaw = root['experimental'];
    if (experimentalRaw is! Map) return configJson;
    final experimental = Map<String, dynamic>.from(experimentalRaw);
    final clashApiRaw = experimental['clash_api'];
    if (clashApiRaw is! Map) return configJson;
    final clashApi = Map<String, dynamic>.from(clashApiRaw);
    final controller = clashApi['external_controller'];
    if (controller is! String || controller.trim().isEmpty) return configJson;
    clashApi['external_controller'] = '127.0.0.1:$port';
    experimental['clash_api'] = clashApi;
    root['experimental'] = experimental;
    return jsonEncode(root);
  } catch (_) {
    return configJson;
  }
}
