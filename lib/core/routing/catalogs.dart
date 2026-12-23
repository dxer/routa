import '../models/routing.dart';

import '../l10n.dart';
class RuleSetEntry {
  const RuleSetEntry({
    required this.id,
    required this.nameZh,
    required this.nameEn,
    required this.category,
  });

  final String id;
  final String nameZh;
  final String nameEn;
  final String category; // scene | dns

  String name(bool isZh) => trForBool(isZh, nameZh, nameEn);

  String get repo => id.startsWith('geoip-') ? 'sing-geoip' : 'sing-geosite';
  String get fileName => '$id.srs';

  List<String> get urls => [
        'https://raw.githubusercontent.com/SagerNet/$repo/rule-set/$fileName',
        'https://cdn.jsdelivr.net/gh/SagerNet/$repo@rule-set/$fileName',
        'https://ghfast.top/https://raw.githubusercontent.com/SagerNet/$repo/rule-set/$fileName',
      ];
}

class RuleSetCatalog {
  static const entries = <RuleSetEntry>[
    RuleSetEntry(id: 'geosite-openai', nameZh: 'OpenAI', nameEn: 'OpenAI', category: 'scene'),
    RuleSetEntry(id: 'geosite-anthropic', nameZh: 'Anthropic', nameEn: 'Anthropic', category: 'scene'),
    RuleSetEntry(id: 'geosite-google-gemini', nameZh: 'Google Gemini', nameEn: 'Google Gemini', category: 'scene'),
    RuleSetEntry(id: 'geosite-category-ai-!cn', nameZh: 'AI 服务（海外）', nameEn: 'AI services (global)', category: 'scene'),
    RuleSetEntry(id: 'geosite-github', nameZh: 'GitHub', nameEn: 'GitHub', category: 'scene'),
    RuleSetEntry(id: 'geosite-docker', nameZh: 'Docker', nameEn: 'Docker', category: 'scene'),
    RuleSetEntry(id: 'geosite-category-dev', nameZh: '开发者服务', nameEn: 'Developer services', category: 'scene'),
    RuleSetEntry(id: 'geosite-youtube', nameZh: 'YouTube', nameEn: 'YouTube', category: 'scene'),
    RuleSetEntry(id: 'geosite-netflix', nameZh: 'Netflix', nameEn: 'Netflix', category: 'scene'),
    RuleSetEntry(id: 'geosite-disney', nameZh: 'Disney+', nameEn: 'Disney+', category: 'scene'),
    RuleSetEntry(id: 'geosite-spotify', nameZh: 'Spotify', nameEn: 'Spotify', category: 'scene'),
    RuleSetEntry(id: 'geosite-twitch', nameZh: 'Twitch', nameEn: 'Twitch', category: 'scene'),
    RuleSetEntry(id: 'geosite-telegram', nameZh: 'Telegram', nameEn: 'Telegram', category: 'scene'),
    RuleSetEntry(id: 'geosite-google', nameZh: 'Google', nameEn: 'Google', category: 'scene'),
    RuleSetEntry(id: 'geosite-cn', nameZh: '中国大陆域名', nameEn: 'China domains', category: 'scene'),
    RuleSetEntry(id: 'geoip-cn', nameZh: '中国大陆 IP', nameEn: 'China IPs', category: 'scene'),
    RuleSetEntry(id: 'geosite-category-ads-all', nameZh: '广告与追踪', nameEn: 'Ads & tracking', category: 'scene'),
  ];

  static RuleSetEntry? byId(String id) {
    for (final e in entries) {
      if (e.id == id) return e;
    }
    return null;
  }
}

class SceneCatalog {
  static List<RuleMatcher> _suffixes(List<String> values) =>
      values.map((v) => RuleMatcher(MatchKind.domainSuffix, v)).toList();

  static List<SceneCard> defaults() => [
        SceneCard(
          id: 'ai',
          titleZh: 'AI 服务',
          titleEn: 'AI Services',
          descriptionZh: 'OpenAI · Claude · Gemini · Cursor',
          descriptionEn: 'OpenAI · Claude · Gemini · Cursor',
          emoji: '🤖',
          builtin: true,
          enabled: true,
          target: const RouteTarget(TargetKind.proxy),
          ruleSetIds: const [
            'geosite-openai',
            'geosite-anthropic',
            'geosite-google-gemini',
            'geosite-category-ai-!cn',
          ],
          matchers: _suffixes([
            'openai.com',
            'chatgpt.com',
            'oaistatic.com',
            'oaiusercontent.com',
            'anthropic.com',
            'claude.ai',
            'claudeusercontent.com',
            'gemini.google.com',
            'generativelanguage.googleapis.com',
            'aistudio.google.com',
            'bard.google.com',
            'perplexity.ai',
            'poe.com',
            'cursor.sh',
            'cursor.com',
            'copilot.microsoft.com',
            'githubcopilot.com',
            'midjourney.com',
            'x.ai',
            'grok.com',
          ]),
        ),
        SceneCard(
          id: 'dev',
          titleZh: '开发与技术服务',
          titleEn: 'Developer Services',
          descriptionZh: 'GitHub · Docker · npm · PyPI',
          descriptionEn: 'GitHub · Docker · npm · PyPI',
          emoji: '💻',
          builtin: true,
          enabled: false,
          target: const RouteTarget(TargetKind.proxy),
          ruleSetIds: const ['geosite-github', 'geosite-docker', 'geosite-category-dev'],
          matchers: _suffixes([
            'github.com',
            'githubusercontent.com',
            'githubassets.com',
            'github.io',
            'docker.com',
            'docker.io',
            'npmjs.org',
            'npmjs.com',
            'pypi.org',
            'pub.dev',
            'crates.io',
            'packagist.org',
            'stackoverflow.com',
            'stackexchange.com',
            'gitlab.com',
            'bitbucket.org',
            'huggingface.co',
            'vercel.com',
            'cloudflare.com',
            'developers.cloudflare.com',
          ]),
        ),
        SceneCard(
          id: 'streaming',
          titleZh: '流媒体',
          titleEn: 'Streaming',
          descriptionZh: 'YouTube · Netflix · Disney+ · Spotify',
          descriptionEn: 'YouTube · Netflix · Disney+ · Spotify',
          emoji: '🎬',
          builtin: true,
          enabled: false,
          target: const RouteTarget(TargetKind.proxy),
          ruleSetIds: const [
            'geosite-youtube',
            'geosite-netflix',
            'geosite-disney',
            'geosite-spotify',
            'geosite-twitch',
          ],
          matchers: _suffixes([
            'youtube.com',
            'googlevideo.com',
            'ytimg.com',
            'netflix.com',
            'nflxvideo.net',
            'nflximg.net',
            'disneyplus.com',
            'disney-plus.net',
            'bamgrid.com',
            'spotify.com',
            'scdn.co',
            'twitch.tv',
            'ttvnw.net',
            'hulu.com',
            'hbomax.com',
            'primevideo.com',
          ]),
        ),
        SceneCard(
          id: 'cn-lan',
          titleZh: '国内与局域网',
          titleEn: 'China & LAN',
          descriptionZh: '大陆站点、私有网段与本地地址直连',
          descriptionEn: 'Direct for China sites, private ranges and localhost',
          emoji: '🏠',
          builtin: true,
          enabled: true,
          target: const RouteTarget(TargetKind.direct),
          ruleSetIds: const ['geosite-cn', 'geoip-cn'],
          matchers: [
            const RuleMatcher(MatchKind.domainSuffix, 'cn'),
            const RuleMatcher(MatchKind.domainSuffix, 'localhost'),
            const RuleMatcher(MatchKind.ipCidr, '10.0.0.0/8'),
            const RuleMatcher(MatchKind.ipCidr, '172.16.0.0/12'),
            const RuleMatcher(MatchKind.ipCidr, '192.168.0.0/16'),
            const RuleMatcher(MatchKind.ipCidr, '127.0.0.0/8'),
            const RuleMatcher(MatchKind.ipCidr, '169.254.0.0/16'),
            const RuleMatcher(MatchKind.ipCidr, 'fc00::/7'),
            const RuleMatcher(MatchKind.ipCidr, 'fe80::/10'),
            const RuleMatcher(MatchKind.ipCidr, '::1/128'),
          ],
        ),
        SceneCard(
          id: 'ads',
          titleZh: '广告与追踪拦截',
          titleEn: 'Ads & Tracking',
          descriptionZh: '拦截常见广告、统计与追踪域名',
          descriptionEn: 'Reject common ad, analytics and tracking domains',
          emoji: '🛡️',
          builtin: true,
          enabled: false,
          target: const RouteTarget(TargetKind.reject),
          ruleSetIds: const ['geosite-category-ads-all'],
          matchers: _suffixes([
            'doubleclick.net',
            'googlesyndication.com',
            'googleadservices.com',
            'google-analytics.com',
            'adservice.google.com',
            'ads.facebook.com',
            'unityads.unity3d.com',
            'applovin.com',
            'adjust.com',
            'appsflyer.com',
          ]),
        ),
      ];
}

class MatchKindLabels {
  static String zh(MatchKind kind) => switch (kind) {
        MatchKind.domainSuffix => '域名后缀',
        MatchKind.domain => '完整域名',
        MatchKind.domainKeyword => '域名关键词',
        MatchKind.domainRegex => '域名正则',
        MatchKind.ipCidr => 'IP / CIDR',
        MatchKind.port => '目标端口',
        MatchKind.processName => '进程名',
        MatchKind.packageName => '应用包名',
      };

  static String en(MatchKind kind) => switch (kind) {
        MatchKind.domainSuffix => 'Domain suffix',
        MatchKind.domain => 'Exact domain',
        MatchKind.domainKeyword => 'Domain keyword',
        MatchKind.domainRegex => 'Domain regex',
        MatchKind.ipCidr => 'IP / CIDR',
        MatchKind.port => 'Destination port',
        MatchKind.processName => 'Process name',
        MatchKind.packageName => 'Package name',
      };

  static String label(MatchKind kind, bool isZh) => trForBool(isZh, zh(kind), en(kind));

  static String placeholder(MatchKind kind, bool isZh) => switch (kind) {
        MatchKind.domainSuffix => trForBool(isZh, '例如 openai.com', 'e.g. openai.com'),
        MatchKind.domain => trForBool(isZh, '例如 api.example.com', 'e.g. api.example.com'),
        MatchKind.domainKeyword => trForBool(isZh, '例如 google', 'e.g. google'),
        MatchKind.domainRegex => trForBool(isZh, r'例如 ^api\.example\.com$', r'e.g. ^api\.example\.com$'),
        MatchKind.ipCidr => trForBool(isZh, '例如 10.0.0.0/8', 'e.g. 10.0.0.0/8'),
        MatchKind.port => trForBool(isZh, '例如 443 或 8000:9000', 'e.g. 443 or 8000:9000'),
        MatchKind.processName => trForBool(isZh, '例如 chrome.exe', 'e.g. chrome.exe'),
        MatchKind.packageName => trForBool(isZh, '例如 com.tencent.mm', 'e.g. com.tencent.mm'),
      };

  static String targetLabel(
    RouteTarget target, {
    required bool isZh,
    String Function(String code)? regionLabel,
    String Function(String id)? groupLabel,
  }) {
    switch (target.kind) {
      case TargetKind.direct:
        return trForBool(isZh, '直连', 'Direct');
      case TargetKind.proxy:
        return trForBool(isZh, '默认代理', 'Default proxy');
      case TargetKind.auto:
        return trForBool(isZh, '自动优选', 'Auto select');
      case TargetKind.reject:
        return trForBool(isZh, '拦截', 'Reject');
      case TargetKind.region:
        final code = target.value ?? 'other';
        final label = regionLabel?.call(code) ?? code.toUpperCase();
        return trForBoolArgs(isZh, '地区 · {0}', 'Region · {0}', [label]);
      case TargetKind.group:
        final id = target.value ?? '';
        final label = groupLabel?.call(id) ?? id;
        return trForBoolArgs(isZh, '节点组 · {0}', 'Group · {0}', [label]);
      case TargetKind.node:
        return target.value ?? (trForBool(isZh, '指定节点', 'Specific node'));
    }
  }
}
