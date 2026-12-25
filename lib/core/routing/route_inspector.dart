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
      final matched = matchMatchers(rule.matchers, host, port, isIp);
      if (matched == true) {
        return RouteVerdict(
          input: query,
          host: host,
          port: port,
          isIp: isIp,
          stage: 'custom',
          target: rule.target,
          rule: rule,
          detail: _matchersDetail(rule.matchers),
        );
      }
      if (matched == null) runtimeRule ??= rule;
    }

    SceneCard? possibleRuleSetScene;
    for (final scene in scenes) {
      if (!scene.enabled) continue;
      if (scene.matchers.isNotEmpty) {
        final matched = matchMatchers(scene.matchers, host, port, isIp);
        if (matched == true) {
          return RouteVerdict(
            input: query,
            host: host,
            port: port,
            isIp: isIp,
            stage: 'scene-inline',
            target: scene.target,
            scene: scene,
            detail: _matchersDetail(scene.matchers),
          );
        }
        if (matched == null && runtimeRule == null) {
          runtimeRule = CustomRule(
            id: 'scene-${scene.id}',
            enabled: true,
            matchers: scene.matchers,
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
        detail: _matchersDetail(runtimeRule.matchers),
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
    if (v.isEmpty) return L10n.resolve(isZh).value_is_required_dbf8c3;
    switch (kind) {
      case MatchKind.domainSuffix:
        final suffix = v.startsWith('.') ? v.substring(1) : v;
        if (!_validDomain(suffix)) {
          return L10n.resolve(isZh).enter_a_valid_domain_suffix_e_g_open_9e9152;
        }
      case MatchKind.domain:
        if (!_validDomain(v)) {
          return L10n.resolve(isZh).enter_a_valid_domain_e_g_api_example_d6dadf;
        }
      case MatchKind.domainKeyword:
        if (v.contains(RegExp(r'[\s/:?#@]'))) {
          return L10n.resolve(isZh).keywords_cannot_contain_spaces_or_ff4c27;
        }
      case MatchKind.domainRegex:
        try {
          RegExp(v);
        } catch (_) {
          return L10n.resolve(isZh).invalid_domain_regular_expression_55bb8f;
        }
      case MatchKind.ipCidr:
        if (!isValidCidr(v)) {
          return L10n.resolve(isZh).enter_a_valid_ip_cidr_e_g_10_0_0_0_8_d42d2f;
        }
      case MatchKind.port:
        final normalized = v.replaceAll('-', ':');
        final single = int.tryParse(normalized);
        if (single != null) {
          if (single < 1 || single > 65535) {
            return L10n.resolve(isZh).port_must_be_1_65535_2dafd9;
          }
        } else {
          final parts = normalized.split(':');
          final from = parts.length == 2 ? int.tryParse(parts[0]) : null;
          final to = parts.length == 2 ? int.tryParse(parts[1]) : null;
          if (from == null || to == null || from < 1 || to > 65535 || from > to) {
            return L10n.resolve(isZh).port_must_be_443_or_8000_9000_0b3dbe;
          }
        }
      case MatchKind.packageName:
        if (!_validPackage(v)) {
          return L10n.resolve(isZh).enter_a_valid_package_name_e_g_com_e_bce0e7;
        }
      case MatchKind.processName:
        if (v.contains(RegExp(r'\s'))) {
          return L10n.resolve(isZh).process_name_cannot_contain_spaces_d44ea4;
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

  static String _matchersDetail(List<RuleMatcher> matchers) => matchers
      .map((m) => '${m.kind.name}: ${m.value}')
      .join(' & ');

  /// Mirrors sing-box rule semantics: values of the same matcher kind are OR;
  /// different matcher kinds are AND. Null means runtime-only info is needed.
  static bool? matchMatchers(
    List<RuleMatcher> matchers,
    String host,
    int? port,
    bool isIp,
  ) {
    if (matchers.isEmpty) return false;
    final groups = <MatchKind, List<RuleMatcher>>{};
    for (final matcher in matchers) {
      groups.putIfAbsent(matcher.kind, () => []).add(matcher);
    }
    bool? overall = true;
    for (final group in groups.values) {
      bool? kindResult = false;
      for (final matcher in group) {
        final result = matchMatcher(matcher, host, port, isIp);
        if (result == true) {
          kindResult = true;
          break;
        }
        if (result == null) kindResult = null;
      }
      if (kindResult == false) return false;
      if (kindResult == null) overall = null;
    }
    return overall;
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
