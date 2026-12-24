import 'dart:io';

/// Lightweight local crash logger with bounded disk usage and basic secret
/// redaction. Never sends anything over the network; entries are only included
/// when the user explicitly exports a diagnostics report.
class CrashLog {
  CrashLog._(this.file);

  static const int maxFileBytes = 64 * 1024;
  static const int retainBytes = 32 * 1024;
  static const int reportTailChars = 4096;

  final File file;
  static CrashLog? _instance;

  static void install(String logsDir) {
    final sep = Platform.pathSeparator;
    _instance = CrashLog._(File('$logsDir${sep}crash.log'));
  }

  static CrashLog? get instance => _instance;

  /// Creates an isolated instance for unit tests.
  static CrashLog forFile(File file) => CrashLog._(file);

  static final RegExp _secretPattern = RegExp(
    r'(Bearer\s+[A-Za-z0-9._\-~+/=]+|\b(?:access_token|access_key|api_key|apikey|auth_key|authkey|password|passwd|secret|token|uuid|auth|key|flag|code)=[^&\s,;"]+)',
    caseSensitive: false,
  );

  static final RegExp _urlPattern = RegExp(
    r'''https?://[^\s"'<>]+''',
    caseSensitive: false,
  );

  /// Masks bearer tokens, credential-like key/value pairs and URL credentials
  /// (userinfo, path and query) so diagnostics can be shared safely.
  static String redact(String text) {
    var out = text.replaceAllMapped(_secretPattern, (m) {
      final raw = m.group(0) ?? '';
      if (raw.toLowerCase().startsWith('bearer ')) return 'Bearer [redacted]';
      final eq = raw.indexOf('=');
      if (eq == -1) return '[redacted]';
      return '${raw.substring(0, eq + 1)}[redacted]';
    });
    out = out.replaceAllMapped(_urlPattern, (m) {
      final raw = m.group(0) ?? '';
      final scheme = raw.toLowerCase().startsWith('https://') ? 'https' : 'http';
      final uri = Uri.tryParse(raw);
      if (uri == null || uri.host.isEmpty) return '$scheme://[redacted]';
      final port = uri.hasPort ? ':${uri.port}' : '';
      final hasSuffix = uri.path.isNotEmpty || uri.hasQuery || uri.hasFragment;
      return '${uri.scheme}://${uri.host}$port${hasSuffix ? '/[redacted]' : ''}';
    });
    return out;
  }

  /// Synchronously appends a redacted crash record so it survives process exit.
  void record(String source, Object error, [StackTrace? stack]) {
    try {
      final parent = file.parent;
      if (!parent.existsSync()) parent.createSync(recursive: true);
      final buf = StringBuffer()
        ..writeln('=== ${DateTime.now().toIso8601String()} [$source] ===')
        ..writeln(redact(error.toString()));
      if (stack != null) {
        final trace = redact(stack.toString());
        final lines = trace.split('\n');
        for (final line in lines.take(40)) {
          buf.writeln(line);
        }
      }
      buf.writeln();
      final entry = buf.toString();

      if (file.existsSync() && file.lengthSync() > maxFileBytes) {
        final existing = file.readAsStringSync();
        final trimmed = existing.length > retainBytes
            ? existing.substring(existing.length - retainBytes)
            : existing;
        file.writeAsStringSync('$trimmed$entry', flush: true);
      } else {
        file.writeAsStringSync(entry, mode: FileMode.append, flush: true);
      }
    } catch (_) {
      // Never throw from a crash handler.
    }
  }

  /// Returns the tail of `crash.log` for inclusion in diagnostics exports.
  String readTail({int maxChars = reportTailChars}) {
    try {
      if (!file.existsSync()) return '';
      final text = file.readAsStringSync().trim();
      if (text.isEmpty) return '';
      if (text.length <= maxChars) return text;
      return '... (truncated)\n${text.substring(text.length - maxChars)}';
    } catch (_) {
      return '';
    }
  }
}
