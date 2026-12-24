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
    r'(Bearer\s+[A-Za-z0-9._\-~+/=]+|(?:token|password|passwd|secret|authkey|auth_key|uuid)=[^&\s,;"]+)',
    caseSensitive: false,
  );

  static String redact(String text) {
    return text.replaceAllMapped(_secretPattern, (m) {
      final raw = m.group(0) ?? '';
      if (raw.toLowerCase().startsWith('bearer ')) return 'Bearer [redacted]';
      final eq = raw.indexOf('=');
      if (eq == -1) return '[redacted]';
      return '${raw.substring(0, eq + 1)}[redacted]';
    });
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
