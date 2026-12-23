/// Built-in package presets for Android per-app proxy allow-list mode.
///
/// Only packages that are actually installed are imported; unknown package
/// names are ignored, so the catalog can stay broad across devices and ROMs.
class BuiltInAppRule {
  const BuiltInAppRule({
    required this.id,
    required this.titleZh,
    required this.titleEn,
    required this.packages,
  });

  final String id;
  final String titleZh;
  final String titleEn;
  final List<String> packages;
}

const List<BuiltInAppRule> builtInAppRules = <BuiltInAppRule>[
  BuiltInAppRule(
    id: 'common_proxy_apps',
    titleZh: '常用代理应用',
    titleEn: 'Common proxy apps',
    packages: <String>[
      // Google apps and services needed by them.
      'com.google.android.youtube',
      'com.google.android.apps.youtube.music',
      'com.google.android.gm',
      'com.android.chrome',
      'com.google.android.apps.maps',
      'com.google.android.googlequicksearchbox',
      'com.google.android.apps.photos',
      'com.google.android.calendar',
      'com.google.android.apps.docs',
      'com.google.android.apps.tachyon',
      'com.google.android.apps.bard',
      'com.google.android.apps.translate',
      // AI tools.
      'com.openai.chatgpt',
      'com.anthropic.claude',
      'ai.x.grok',
      'ai.perplexity.app.android',
      'com.microsoft.copilot',
      // Messaging and social apps.
      'org.telegram.messenger',
      'org.telegram.messenger.web',
      'org.telegram.plus',
      'com.whatsapp',
      'com.whatsapp.w4b',
      'com.instagram.android',
      'com.facebook.katana',
      'com.facebook.orca',
      'com.facebook.lite',
      'com.twitter.android',
      'com.discord',
      'com.reddit.frontpage',
      'com.zhiliaoapp.musically',
      'com.ss.android.ugc.trill',
      'com.snapchat.android',
      'com.linkedin.android',
      'com.pinterest',
      'org.thoughtcrime.securesms',
      'com.Slack',
      'com.microsoft.teams',
      // Streaming and music.
      'com.netflix.mediaclient',
      'com.disney.disneyplus',
      'com.spotify.music',
      'com.amazon.avod.thirdpartyclient',
      'tv.twitch.android.app',
      'com.soundcloud.android',
      // Browsers, developer and cloud apps.
      'com.github.android',
      'com.dropbox.android',
      'com.microsoft.emmx',
      'com.microsoft.office.outlook',
      'org.mozilla.firefox',
      'com.brave.browser',
    ],
  ),
  BuiltInAppRule(
    id: 'google_services',
    titleZh: 'Google 服务',
    titleEn: 'Google services',
    packages: <String>[
      'com.google.android.gms',
      'com.google.android.gsf',
      'com.android.vending',
    ],
  ),
];

int countInstalledBuiltInApps({
  required Set<String> installedPackages,
  required BuiltInAppRule rule,
}) {
  return rule.packages.where(installedPackages.contains).toSet().length;
}

int countPendingBuiltInApps({
  required Iterable<String> selected,
  required Set<String> installedPackages,
  required BuiltInAppRule rule,
}) {
  final chosen = selected.toSet();
  return rule.packages
      .where(
        (packageName) =>
            installedPackages.contains(packageName) &&
            !chosen.contains(packageName),
      )
      .toSet()
      .length;
}

/// Merges installed matches from [rule] into the existing allow-list without
/// removing user selections or creating duplicates.
List<String> mergeBuiltInAppSelection({
  required Iterable<String> selected,
  required Set<String> installedPackages,
  required BuiltInAppRule rule,
}) {
  final next = List<String>.of(selected);
  final known = next.toSet();
  final additions =
      rule.packages.where(installedPackages.contains).toSet().toList()..sort();
  for (final packageName in additions) {
    if (known.add(packageName)) next.add(packageName);
  }
  return next;
}
