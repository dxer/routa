import 'dart:convert';
import 'dart:io';

import '../engine/android_vpn_channel.dart';

/// Native file dialogs via Windows PowerShell/WinForms and Android SAF so the
/// app stays free of extra third-party file picker plugins.
class LocalDialog {
  static String windowsSaveFilter(String suggestedName) {
    final lower = suggestedName.trim().toLowerCase();
    if (lower.endsWith('.txt') || lower.endsWith('.log')) {
      return 'Text files (*.txt;*.log)|*.txt;*.log|All files (*.*)|*.*';
    }
    if (lower.endsWith('.yaml') || lower.endsWith('.yml')) {
      return 'YAML files (*.yaml;*.yml)|*.yaml;*.yml|All files (*.*)|*.*';
    }
    return 'JSON files (*.json)|*.json|All files (*.*)|*.*';
  }

  static Future<String?> pickTextFile({String title = 'Select a file'}) async {
    if (!Platform.isWindows) return null;
    final script = r'''
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Add-Type -AssemblyName System.Windows.Forms
$d = New-Object System.Windows.Forms.OpenFileDialog
$d.Title = '__TITLE__'
$d.Filter = 'Config files (*.json;*.yaml;*.yml;*.txt;*.conf)|*.json;*.yaml;*.yml;*.txt;*.conf|All files (*.*)|*.*'
if ($d.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { [Console]::Out.Write($d.FileName) }
'''.replaceAll('__TITLE__', title.replaceAll("'", "''"));
    try {
      final res = await Process.run(
        'powershell',
        ['-NoProfile', '-STA', '-Command', script],
        stdoutEncoding: utf8,
      ).timeout(const Duration(minutes: 5));
      final path = res.stdout.toString().trim();
      if (path.isEmpty) return null;
      return path;
    } catch (_) {
      return null;
    }
  }

  static bool get supportsFilePicker => Platform.isAndroid || Platform.isWindows;

  static Future<String?> pickTextFileContent({String title = 'Select a file'}) async {
    if (Platform.isAndroid) {
      return AndroidVpnChannel.pickTextFile();
    }
    final path = await pickTextFile(title: title);
    if (path == null) return null;
    final file = File(path);
    if (!file.existsSync()) return null;
    return file.readAsString();
  }

  static Future<String?> saveTextFile({required String suggestedName, required String content, String title = 'Save file'}) async {
    if (Platform.isAndroid) {
      return AndroidVpnChannel.saveTextFile(suggestedName: suggestedName, content: content);
    }
    if (!Platform.isWindows) return null;
    final tempFile = File('${Directory.systemTemp.path}${Platform.pathSeparator}routa_export_${DateTime.now().microsecondsSinceEpoch}.tmp');
    await tempFile.writeAsString(content, flush: true);
    final safeTitle = title.replaceAll("'", "''");
    final safeName = suggestedName.replaceAll("'", "''");
    final safeFilter = windowsSaveFilter(suggestedName).replaceAll("'", "''");
    final tempPath = tempFile.path.replaceAll("'", "''");
    final script = r'''
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
Add-Type -AssemblyName System.Windows.Forms
$d = New-Object System.Windows.Forms.SaveFileDialog
$d.Title = '__TITLE__'
$d.FileName = '__NAME__'
$d.Filter = '__FILTER__'
if ($d.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
  Copy-Item -LiteralPath '__TEMP__' -Destination $d.FileName -Force
  [Console]::Out.Write($d.FileName)
}
'''
        .replaceAll('__TITLE__', safeTitle)
        .replaceAll('__NAME__', safeName)
        .replaceAll('__FILTER__', safeFilter)
        .replaceAll('__TEMP__', tempPath);
    try {
      final res = await Process.run(
        'powershell',
        ['-NoProfile', '-STA', '-Command', script],
        stdoutEncoding: utf8,
      ).timeout(const Duration(minutes: 5));
      final path = res.stdout.toString().trim();
      return path.isEmpty ? null : path;
    } catch (_) {
      return null;
    } finally {
      try {
        if (tempFile.existsSync()) tempFile.deleteSync();
      } catch (_) {}
    }
  }
}
