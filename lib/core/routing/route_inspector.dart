import '../models/app_settings.dart';
import '../models/routing.dart';

import '../l10n.dart';
class RouteVerdict {
  const RouteVerdict({
    required this.input,
    required this.host,
    this.port,
    required this.isIp,
    required this.stage,
    required this.target,
    this.detail,
    this.rule,
    this.scene,
    this.uncertain = false,
  });

  final String input;
  final String host;
  final int? port;
  final bool isIp;

  /// custom | scene-inline | scene-ruleset | final | global | direct
  final String stage;
  final RouteTarget target;
  final String? detail;
  final CustomRule? rule;
  final SceneCard? scene;
  final bool uncertain;
}

/// Client-side mirror of the compiler's rule order. It allows the UI to show
/// where a domain/IP would go without restarting the core.
class RouteInspector {
  static RouteVerdict inspect({
    required String query,
    required AppSettings settings,
    required List<SceneCard> scenes,
    required List<CustomRule> customRules,
    required RouteTarget finalTarget,
    Set<String> availableRuleSets = const {},
    bool useRuleSets = true,
  }) {
    final parsed = parseQuery(query);
    final host = parsed.$1;
    final port = parsed.$2;
    final isIp = isIpLiteral(host);

    if (settings.proxyMode == ProxyMode.global) {
      return RouteVerdict(
        input: query,
        host: host,
        port: port,
        isIp: isIp,
        stage: 'global',
        target: const RouteTarget(TargetKind.proxy),
        detail: 'global',
      );
    }
    if (settings.proxyMode == ProxyMode.direct) {
      return RouteVerdict(
        input: query,
        host: host,
        port: port,
        isIp: isIp,
        stage: 'direct',
        target: const RouteTarget(TargetKind.direct),
        detail: 'direct',
      );
    }

    CustomRule? runtimeRule;
    for (final rule in customRules) {
      if (!rule.enabled) continue;
      final matched = matchMatcher(rule.matcher, host, port, isIp);
      if (matched == true) {
        return RouteVerdict(
          input: query,
          host: host,
          port: port,
          isIp: isIp,
          stage: 'custom',
          target: rule.target,
          rule: rule,
          detail: '${rule.matcher.kind.name}: ${rule.matcher.value}',
        );
      }
      if (matched == null) runtimeRule ??= rule;
    }

    SceneCard? possibleRuleSetScene;
    for (final scene in scenes) {
      if (!scene.enabled) continue;
      for (final matcher in scene.matchers) {
        final matched = matchMatcher(matcher, host, port, isIp);
        if (matched == true) {
          return RouteVerdict(
            input: query,
            host: host,
            port: port,
            isIp: isIp,
            stage: 'scene-inline',
            target: scene.target,
            scene: scene,
            detail: '${matcher.kind.name}: ${matcher.value}',
          );
        }
        if (matched == null && runtimeRule == null) {
          runtimeRule = CustomRule(
            id: 'scene-${scene.id}',
            enabled: true,
            matcher: matcher,
            target: scene.target,
          );
        }
      }
      if (possibleRuleSetScene == null &&
          useRuleSets &&
          scene.ruleSetIds.any(availableRuleSets.contains)) {
        possibleRuleSetScene = scene;
      }
    }

    if (runtimeRule != null) {
      return RouteVerdict(
        input: query,
        host: host,
        port: port,
        isIp: isIp,
        stage: 'runtime',
        target: runtimeRule.target,
        rule: runtimeRule,
        detail: '${runtimeRule.matcher.kind.name}: ${runtimeRule.matcher.value}',
        uncertain: true,
      );
    }

    if (possibleRuleSetScene != null) {
      return RouteVerdict(
        input: query,
        host: host,
        port: port,
        isIp: isIp,
        stage: 'scene-ruleset',
        target: possibleRuleSetScene.target,
        scene: possibleRuleSetScene,
        detail: possibleRuleSetScene.ruleSetIds.join(', '),
        uncertain: true,
      );
    }

    return RouteVerdict(
      input: query,
      host: host,
      port: port,
      isIp: isIp,
      stage: 'final',
      target: finalTarget,
      detail: 'final',
    );
  }

  static (String, int?) parseQuery(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return ('', null);
    final schemeIdx = s.indexOf('://');
    if (schemeIdx >= 0) s = s.substring(schemeIdx + 3);
    final slash = s.indexOf('/');
    if (slash >= 0) s = s.substring(0, slash);
    final q = s.indexOf('?');
    if (q >= 0) s = s.substring(0, q);
    s = s.toLowerCase();
    // Strip credentials if any.
    final at = s.lastIndexOf('@');
    if (at >= 0) s = s.substring(at + 1);
    int? port;
    if (s.startsWith('[')) {
      final end = s.indexOf(']');
      if (end > 0) {
        final rest = s.substring(end + 1);
        if (rest.startsWith(':')) port = int.tryParse(rest.substring(1));
        s = s.substring(1, end);
      }
    } else {
      final firstColon = s.indexOf(':');
      final lastColon = s.lastIndexOf(':');
      if (firstColon >= 0 && firstColon == lastColon) {
        final maybePort = int.tryParse(s.substring(firstColon + 1));
        if (maybePort != null) {
          port = maybePort;
          s = s.substring(0, firstColon);
        }
      }
    }
    if (s.endsWith('.')) s = s.substring(0, s.length - 1);
    return (s, port);
  }

  /// Validates a rule matcher value before it is persisted/compiled.
  /// Returns a localized error message, or null when the value is usable.
  static String? validateMatcher(MatchKind kind, String raw, {required bool isZh}) {
    final v = raw.trim();
    if (v.isEmpty) return trForBool(isZh, '请填写匹配内容', 'Value is required');
    switch (kind) {
      case MatchKind.domainSuffix:
        final suffix = v.startsWith('.') ? v.substring(1) : v;
        if (!_validDomain(suffix)) {
          return trForBool(isZh, '请输入有效域名后缀，如 openai.com', 'Enter a valid domain suffix, e.g. openai.com');
        }
      case MatchKind.domain:
        if (!_validDomain(v)) {
          return trForBool(isZh, '请输入有效域名，如 api.example.com', 'Enter a valid domain, e.g. api.example.com');
        }
      case MatchKind.domainKeyword:
        if (v.contains(RegExp(r'[\s/:?#@]'))) {
          return trForBool(isZh, '域名关键词不能包含空格或 / : ? # @', 'Keywords cannot contain spaces or / : ? # @');
        }
      case MatchKind.domainRegex:
        try {
          RegExp(v);
        } catch (_) {
          return trForBool(isZh, '域名正则表达式无效', 'Invalid domain regular expression');
        }
      case MatchKind.ipCidr:
        if (!isValidCidr(v)) {
          return trForBool(isZh, '请输入有效 IP/CIDR，如 10.0.0.0/8 或 1.1.1.1/32', 'Enter a valid IP/CIDR, e.g. 10.0.0.0/8 or 1.1.1.1/32');
        }
      case MatchKind.port:
        final normalized = v.replaceAll('-', ':');
        final single = int.tryParse(normalized);
        if (single != null) {
          if (single < 1 || single > 65535) {
            return trForBool(isZh, '端口范围为 1–65535', 'Port must be 1–65535');
          }
        } else {
          final parts = normalized.split(':');
          final from = parts.length == 2 ? int.tryParse(parts[0]) : null;
          final to = parts.length == 2 ? int.tryParse(parts[1]) : null;
          if (from == null || to == null || from < 1 || to > 65535 || from > to) {
            return trForBool(isZh, '端口格式应为 443 或 8000:9000', 'Port must be 443 or 8000:9000');
          }
        }
      case MatchKind.packageName:
        if (!_validPackage(v)) {
          return trForBool(isZh, '请输入有效应用包名，如 com.example.app', 'Enter a valid package name, e.g. com.example.app');
        }
      case MatchKind.processName:
        if (v.contains(RegExp(r'\s'))) {
          return trForBool(isZh, '进程名不能包含空格', 'Process name cannot contain spaces');
        }
    }
    return null;
  }

  static bool _validDomain(String input) {
    var v = input.trim();
    if (v.endsWith('.')) v = v.substring(0, v.length - 1);
    if (v.isEmpty || v.length > 253) return false;
    if (v.contains(RegExp(r'[\s/:?#@\[\]]'))) return false;
    for (final label in v.split('.')) {
      if (label.isEmpty || label.length > 63) return false;
      if (label.startsWith('-') || label.endsWith('-')) return false;
      for (final rune in label.runes) {
        if (rune <= 0x20 || rune == 0x7f) return false;
      }
    }
    return true;
  }

  static bool _validPackage(String input) {
    if (input.isEmpty) return false;
    final parts = input.split('.');
    if (parts.length < 2) return false;
    for (final part in parts) {
      if (part.isEmpty || !RegExp(r'^[A-Za-z0-9_]+$').hasMatch(part)) return false;
    }
    return true;
  }

  static bool isValidCidr(String raw) {
    final v = raw.trim();
    final slash = v.indexOf('/');
    if (slash <= 0 || slash != v.lastIndexOf('/') || slash == v.length - 1) return false;
    final address = v.substring(0, slash);
    final prefix = int.tryParse(v.substring(slash + 1));
    if (prefix == null || prefix < 0) return false;
    if (address.contains(':')) {
      return prefix <= 128 && _parseIpv6(address) != null;
    }
    return prefix <= 32 && _parseIpv4(address) != null;
  }

  static bool isIpLiteral(String host) {
    if (host.isEmpty) return false;
    if (host.contains(':')) return _parseIpv6(host) != null;
    return _parseIpv4(host) != null;
  }

  /// Returns true/false when decidable, null when the matcher needs runtime
  /// information that is unavailable locally (process, package, missing port).
  static bool? matchMatcher(RuleMatcher matcher, String host, int? port, bool isIp) {
    final v = matcher.value.trim().toLowerCase();
    if (v.isEmpty) return false;
    switch (matcher.kind) {
      case MatchKind.domainSuffix:
        if (isIp) return false;
        final suffix = v.startsWith('.') ? v.substring(1) : v;
        return host == suffix || host.endsWith('.$suffix');
      case MatchKind.domain:
        return !isIp && host == v;
      case MatchKind.domainKeyword:
        return !isIp && host.contains(v);
      case MatchKind.domainRegex:
        if (isIp) return false;
        try {
          return RegExp(v, caseSensitive: false).hasMatch(host);
        } catch (_) {
          return false;
        }
      case MatchKind.ipCidr:
        if (!isIp) return false;
        return cidrContains(v, host);
      case MatchKind.port:
        if (port == null) return null;
        final normalized = v.replaceAll('-', ':');
        final single = int.tryParse(normalized);
        if (single != null) return port == single;
        final parts = normalized.split(':');
        if (parts.length == 2) {
          final from = int.tryParse(parts[0]);
          final to = int.tryParse(parts[1]);
          if (from != null && to != null) return port >= from && port <= to;
        }
        return false;
      case MatchKind.processName:
      case MatchKind.packageName:
        return null;
    }
  }

  static bool cidrContains(String cidr, String ip) {
    final parts = cidr.split('/');
    if (parts.length != 2) return ip == cidr;
    final network = parts[0];
    final prefix = int.tryParse(parts[1]);
    if (prefix == null || prefix < 0) return false;
    if (network.contains(':')) {
      final net = _parseIpv6(network);
      final addr = _parseIpv6(ip);
      if (net == null || addr == null || prefix > 128) return false;
      final shift = 128 - prefix;
      return (net >> shift) == (addr >> shift);
    }
    final net = _parseIpv4(network);
    final addr = _parseIpv4(ip);
    if (net == null || addr == null || prefix > 32) return false;
    final shift = 32 - prefix;
    return (net >> shift) == (addr >> shift);
  }

  static BigInt? _parseIpv4(String input) {
    final parts = input.split('.');
    if (parts.length != 4) return null;
    var value = BigInt.zero;
    for (final p in parts) {
      if (p.isEmpty || !RegExp(r'^\d{1,3}$').hasMatch(p)) return null;
      final n = int.tryParse(p);
      if (n == null || n < 0 || n > 255) return null;
      value = (value << 8) | BigInt.from(n);
    }
    return value;
  }

  static BigInt? _parseIpv6(String input) {
    if (input.isEmpty) return null;
    final doubleColon = input.indexOf('::');
    List<String> left;
    List<String> right;
    if (doubleColon >= 0) {
      if (input.indexOf('::', doubleColon + 1) >= 0) return null;
      final l = input.substring(0, doubleColon);
      final r = input.substring(doubleColon + 2);
      left = l.isEmpty ? <String>[] : l.split(':');
      right = r.isEmpty ? <String>[] : r.split(':');
      final missing = 8 - left.length - right.length;
      if (missing < 0) return null;
      final groups = <String>[...left, ...List.filled(missing, '0'), ...right];
      return _groupsToBigInt(groups);
    }
    final groups = input.split(':');
    if (groups.length != 8) return null;
    return _groupsToBigInt(groups);
  }

  static BigInt? _groupsToBigInt(List<String> groups) {
    if (groups.length != 8) return null;
    var value = BigInt.zero;
    for (final g in groups) {
      if (g.isEmpty || g.length > 4 || !RegExp(r'^[0-9a-f]+$').hasMatch(g)) return null;
      value = (value << 16) | BigInt.from(int.parse(g, radix: 16));
    }
    return value;
  }
}
