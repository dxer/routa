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

  String name(bool isZh) {
    final l = L10n.resolve(isZh);
    return switch (id) {
      'geosite-category-ai-!cn' => l.ruleset_ai_global,
      'geosite-category-dev' => l.ruleset_dev,
      'geosite-cn' => l.ruleset_cn_domain,
      'geoip-cn' => l.ruleset_cn_ip,
      'geosite-category-ads-all' => l.ruleset_ads,
      _ => isZh ? nameZh : nameEn,
    };
  }

  String get repo => id.startsWith('geoip-') ? 'sing-geoip' : 'sing-geosite';
  String get fileName => '$id.srs';

  List<String> get urls => [
        'https://raw.githubusercontent.com/SagerNet/$repo/rule-set/$fileName',
        'https://cdn.jsdelivr.net/gh/SagerNet/$repo@rule-set/$fileName',
        'https://fastly.jsdelivr.net/gh/SagerNet/$repo@rule-set/$fileName',
        'https://gcore.jsdelivr.net/gh/SagerNet/$repo@rule-set/$fileName',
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
  static String label(MatchKind kind, bool isZh) {
    final l = L10n.resolve(isZh);
    return switch (kind) {
      MatchKind.domainSuffix => l.match_domain_suffix,
      MatchKind.domain => l.match_domain,
      MatchKind.domainKeyword => l.match_domain_keyword,
      MatchKind.domainRegex => l.match_domain_regex,
      MatchKind.ipCidr => l.match_ip_cidr,
      MatchKind.port => l.match_port,
      MatchKind.processName => l.match_process_name,
      MatchKind.packageName => l.match_package_name,
    };
  }

  static String placeholder(MatchKind kind, bool isZh) => switch (kind) {
        MatchKind.domainSuffix => L10n.resolve(isZh).e_g_openai_com_09b1fc,
        MatchKind.domain => L10n.resolve(isZh).e_g_api_example_com_5c0105,
        MatchKind.domainKeyword => L10n.resolve(isZh).e_g_google_5e0d9d,
        MatchKind.domainRegex => L10n.resolve(isZh).e_g_api_example_com_c71560,
        MatchKind.ipCidr => L10n.resolve(isZh).e_g_10_0_0_0_8_e5741d,
        MatchKind.port => L10n.resolve(isZh).e_g_443_or_8000_9000_aa1097,
        MatchKind.processName => L10n.resolve(isZh).e_g_chrome_exe_6bce60,
        MatchKind.packageName => L10n.resolve(isZh).e_g_com_tencent_mm_1f95fe,
      };

  static String targetLabel(
    RouteTarget target, {
    required bool isZh,
    String Function(String code)? regionLabel,
    String Function(String id)? groupLabel,
  }) {
    switch (target.kind) {
      case TargetKind.direct:
        return L10n.resolve(isZh).direct_70d485;
      case TargetKind.proxy:
        return L10n.resolve(isZh).default_proxy_936134;
      case TargetKind.auto:
        return L10n.resolve(isZh).auto_select_ee3d97;
      case TargetKind.reject:
        return L10n.resolve(isZh).reject_a0c538;
      case TargetKind.region:
        final code = target.value ?? 'other';
        final label = regionLabel?.call(code) ?? code.toUpperCase();
        return L10n.resolve(isZh).region_arg0_2100eb(l10nArg(label));
      case TargetKind.group:
        final id = target.value ?? '';
        final label = groupLabel?.call(id) ?? id;
        return L10n.resolve(isZh).group_arg0_0c7098(l10nArg(label));
      case TargetKind.node:
        return target.value ?? (L10n.resolve(isZh).specific_node_21ea45);
    }
  }
}
