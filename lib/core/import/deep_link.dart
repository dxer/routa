/// Parsed incoming `routa://` / `clash://` deep link.
class ParsedDeepLink {
  const ParsedDeepLink({
    required this.importText,
    this.name,
    required this.isSubscription,
  });

  final String importText;
  final String? name;

  /// True when [importText] points to a remote subscription URL, false for a
  /// single node / payload import.
  final bool isSubscription;
}

/// Parses the cross-client deep-link formats:
///
/// - `clash://install-config?url=<encoded>&name=<name>`
/// - `routa://install-config?url=<encoded>&name=<name>`
/// - `routa://import?payload=<encoded>` (single share link, JSON or base64)
/// - `routa://?url=<encoded>`
///
/// The `url` parameter may itself be a share link (`vless://…`) or a remote
/// subscription (`https://…`).
ParsedDeepLink? parseDeepLink(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'routa' && scheme != 'clash') return null;

  final q = uri.queryParameters;
  String? text = q['payload'] ?? q['config'] ?? q['node'];
  String? name = q['name'] ?? q['title'];
  if (text == null || text.trim().isEmpty) {
    text = q['url'] ?? q['subscription'] ?? q['link'];
  }
  if ((text == null || text.trim().isEmpty) && uri.path.isNotEmpty && uri.path != '/') {
    final path = Uri.decodeComponent(uri.path.replaceFirst(RegExp(r'^/+'), ''));
    if (path.isNotEmpty) text = path;
  }
  if (text == null || text.trim().isEmpty) return null;
  final importText = text.trim();
  if (name != null && name.trim().isEmpty) name = null;
  final lower = importText.toLowerCase();
  final isSub = lower.startsWith('http://') || lower.startsWith('https://');
  return ParsedDeepLink(
    importText: importText,
    name: name?.trim(),
    isSubscription: isSub,
  );
}
