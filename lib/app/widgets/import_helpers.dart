import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../state/app_controller.dart';
import 'dialogs.dart';
import 'qr_scan_page.dart';

final _shareScheme = RegExp(
  r'^(vless|vmess|trojan|ss|hy2|hysteria2|tuic|anytls|wireguard|wg|mieru|mierus|juicity|tt|trusttunnel|socks|socks5|http|https)://',
  caseSensitive: false,
);

/// Whether [text] is a single remote subscription URL (not a share link).
bool isSubscriptionText(String text) {
  final t = text.trim();
  if (t.isEmpty || t.contains('\n') || t.contains(' ')) return false;
  final uri = Uri.tryParse(t);
  if (uri == null || uri.host.isEmpty) return false;
  if (uri.scheme != 'http' && uri.scheme != 'https') return false;
  return uri.path.length > 1 || uri.hasQuery;
}

/// Detects clipboard / scanned / deep-link content that can be imported.
/// Returns the raw candidate text or null when it does not look importable.
String? detectImportCandidate(String? raw) {
  final t = raw?.trim() ?? '';
  if (t.isEmpty || t.length > 200000) return null;
  if (isSubscriptionText(t)) return t;
  final lines = t.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  if (lines.isEmpty) return null;
  if (_shareScheme.hasMatch(lines.first)) return t;
  // Base64-wrapped link list / sing-box JSON / Clash YAML. Verify the decoded
  // content actually looks like a proxy payload so random long tokens don't
  // trigger an import banner.
  final compact = t.replaceAll(RegExp(r'\s+'), '');
  if (compact.length >= 40 && RegExp(r'^[A-Za-z0-9+/=_-]+$').hasMatch(compact) && _looksLikeEncodedImport(compact)) {
    return t;
  }
  return null;
}

bool _looksLikeEncodedImport(String compact) {
  var current = compact;
  for (var depth = 0; depth < 2; depth++) {
    var s = current.replaceAll('-', '+').replaceAll('_', '/');
    final mod = s.length % 4;
    if (mod == 1) return false;
    if (mod > 0) s = s.padRight(s.length + (4 - mod), '=');
    String decoded;
    try {
      decoded = utf8.decode(base64.decode(s), allowMalformed: true).trim();
    } catch (_) {
      return false;
    }
    if (decoded.contains('://') ||
        decoded.startsWith('{') ||
        decoded.startsWith('[') ||
        RegExp(r'^\s*(proxies|proxy-providers)\s*:', multiLine: true).hasMatch(decoded) ||
        RegExp(r'^\s*-\s+name\s*:', multiLine: true).hasMatch(decoded)) {
      return true;
    }
    current = decoded.replaceAll(RegExp(r'\s+'), '');
    if (current.isEmpty || !RegExp(r'^[A-Za-z0-9+/=_-]+$').hasMatch(current)) return false;
  }
  return false;
}

/// Opens the QR scanner (Android) and imports the decoded result after confirm.
Future<void> scanAndImport(BuildContext context, WidgetRef ref) async {
  final isZh = context.isZh;
  if (!Platform.isAndroid) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(isZh ? '扫码导入当前仅支持 Android' : 'QR scanning is Android-only for now')),
    );
    return;
  }
  final text = await scanQrCode(context);
  if (text == null || !context.mounted) return;
  await confirmAndImportText(
    context,
    ref,
    text,
    sourceLabel: isZh ? '扫码' : 'QR scan',
  );
}

/// Confirms and imports a subscription URL or share-link/JSON payload.
Future<bool> confirmAndImportText(
  BuildContext context,
  WidgetRef ref,
  String rawText, {
  String? name,
  String? sourceLabel,
  bool confirm = true,
}) async {
  final text = rawText.trim();
  if (text.isEmpty) return false;
  final isZh = context.isZh;
  final isSub = isSubscriptionText(text);
  if (confirm) {
    final preview = text.length > 220 ? '${text.substring(0, 220)}…' : text;
    final label = sourceLabel == null || sourceLabel.isEmpty
        ? ''
        : (isZh ? '来源：$sourceLabel\n' : 'Source: $sourceLabel\n');
    final nameLine = name == null || name.isEmpty ? '' : (isZh ? '名称：$name\n' : 'Name: $name\n');
    final ok = await showConfirmDialog(
      context,
      title: isSub ? (isZh ? '导入订阅' : 'Import subscription') : (isZh ? '导入节点 / 配置' : 'Import nodes / config'),
      message: '$label$nameLine$preview',
      confirmLabel: isZh ? '导入' : 'Import',
    );
    if (!ok) return false;
  }
  final controller = ref.read(appControllerProvider.notifier);
  if (isSub) {
    return controller.addSubscriptionFromUrl(text, customName: name);
  }
  return controller.importPayload(text, customName: name);
}
