import '../l10n.dart';
import 'routing.dart';

class DnsPreset {
  const DnsPreset(this.id, this.labelZh, this.labelEn, this.host);
  final String id;
  final String labelZh;
  final String labelEn;
  final String host;

  String label(bool isZh) {
    final l = L10n.resolve(isZh);
    return switch (id) {
      'cloudflare' => l.dns_cloudflare_label,
      'google' => l.dns_google_label,
      'quad9' => l.dns_quad9_label,
      'custom' => l.dns_custom_label,
      'ali' => l.dns_ali_label,
      'dnspod' => l.dns_dnspod_label,
      'system' => l.dns_system_label,
      _ => isZh ? labelZh : labelEn,
    };
  }
}

class DnsPresets {
  static const remote = <DnsPreset>[
    DnsPreset(
      'cloudflare',
      'Cloudflare (1.1.1.1)',
      'Cloudflare (1.1.1.1)',
      '1.1.1.1',
    ),
    DnsPreset('google', 'Google (8.8.8.8)', 'Google (8.8.8.8)', '8.8.8.8'),
    DnsPreset('quad9', 'Quad9 (9.9.9.9)', 'Quad9 (9.9.9.9)', '9.9.9.9'),
    DnsPreset('custom', '自定义 DNS…', 'Custom DNS…', ''),
  ];

  static const direct = <DnsPreset>[
    DnsPreset('ali', '阿里 DNS (223.5.5.5)', 'AliDNS (223.5.5.5)', '223.5.5.5'),
    DnsPreset(
      'dnspod',
      'DNSPod (119.29.29.29)',
      'DNSPod (119.29.29.29)',
      '119.29.29.29',
    ),
    DnsPreset('system', '系统本地 DNS', 'System DNS', 'system'),
    DnsPreset('custom', '自定义 DNS…', 'Custom DNS…', ''),
  ];

  static String hostOfRemote(String id) {
    for (final p in remote) {
      if (p.id == id) return p.host;
    }
    return remote.first.host;
  }

  static String hostOfDirect(String id) {
    for (final p in direct) {
      if (p.id == id) return p.host;
    }
    return direct.first.host;
  }
}

enum ProxyMode { rule, global, direct }

const String legacyDefaultDelayTestUrl = 'https://www.gstatic.com/generate_204';
const String defaultDelayTestUrl = 'http://www.gstatic.com/generate_204';
const List<String> defaultDelayTestUrls = <String>[
  defaultDelayTestUrl,
  'https://www.gstatic.com/generate_204',
  'http://cp.cloudflare.com/generate_204',
];

class AppSettings {
  const AppSettings({
    this.themeMode = 'system',
    this.accent = 'cobalt',
    this.dynamicColor = true,
    this.language = 'zh',
    this.showActivityLogEntry = true,
    this.proxyMode = ProxyMode.rule,
    this.mixedPort = 7890,
    this.allowLan = false,
    this.clashApiPort = 9090,
    this.fakeIp = true,
    this.ipv6 = false,
    this.tunEnabled = false,
    this.tunMtu = 1500,
    this.tunStrictRoute = true,
    this.systemProxy = true,
    this.autoConnect = false,
    this.powerSaver = false,
    this.minimizeToTray = true,
    this.launchAtStartup = false,
    this.remoteDnsId = 'cloudflare',
    this.directDnsId = 'ali',
    this.remoteDnsCustom = '',
    this.directDnsCustom = '',
    this.strictDns = false,
    this.delayTestUrl = defaultDelayTestUrl,
    this.delayTestUrls = defaultDelayTestUrls,
    this.selectedNodeTag,
    this.selectedScope = '',
    this.finalTarget = const RouteTarget(TargetKind.proxy),
    this.useRuleSets = true,
    this.perAppMode = 'off',
    this.perAppList = const [],
    this.perAppBuiltInRules = true,
    this.notifyShowSpeed = true,
    this.notifyShowNode = true,
    this.tailscaleEnabled = false,
    this.tailscaleAuthKey = '',
    this.tailscaleControlUrl = '',
    this.tailscaleHostname = '',
    this.tailscaleExitNode = '',
    this.tailscaleAcceptRoutes = false,
    this.updateFeedUrl = const String.fromEnvironment('ROUTA_UPDATE_URL'),
    this.autoCheckUpdate = true,
    this.dismissedUpdateVersion = '',
    this.lastUpdateCheckEpochMs = 0,
    this.webDavUrl = '',
    this.webDavUsername = '',
    this.webDavPassword = '',
    this.syncConflictPolicy = 'timestamp',
    this.backupRetentionCount = 5,
    this.lastSyncEpochMs = 0,
  });

  final String themeMode; // system | light | dark
  final String accent;
  final bool dynamicColor;
  final String language; // zh | en
  final bool showActivityLogEntry;
  final ProxyMode proxyMode;
  final int mixedPort;
  final bool allowLan;
  final int clashApiPort;
  final bool fakeIp;
  final bool ipv6;
  final bool tunEnabled;
  final int tunMtu;
  final bool tunStrictRoute;
  final bool systemProxy;
  final bool autoConnect;
  final bool powerSaver;
  final bool minimizeToTray;
  final bool launchAtStartup;
  final String remoteDnsId;
  final String directDnsId;
  final String remoteDnsCustom;
  final String directDnsCustom;
  final bool strictDns;
  final String delayTestUrl;
  final List<String> delayTestUrls;
  final String? selectedNodeTag;

  /// Selection scope remembered for scoped pickers/optimization:
  /// `sub:<id>` or `grp:<id>` (empty when unset/legacy).
  final String selectedScope;
  final RouteTarget finalTarget;
  final bool useRuleSets;
  final String perAppMode; // off | exclude | include
  final List<String> perAppList;
  final bool perAppBuiltInRules;
  final bool notifyShowSpeed;
  final bool notifyShowNode;
  final bool tailscaleEnabled;
  final String tailscaleAuthKey;
  final String tailscaleControlUrl;
  final String tailscaleHostname;
  final String tailscaleExitNode;
  final bool tailscaleAcceptRoutes;
  final String updateFeedUrl;
  final bool autoCheckUpdate;
  final String dismissedUpdateVersion;
  final int lastUpdateCheckEpochMs;
  final String webDavUrl;
  final String webDavUsername;
  final String webDavPassword;
  final String syncConflictPolicy; // timestamp | manual
  final int backupRetentionCount;
  final int lastSyncEpochMs;

  AppSettings copyWith({
    String? themeMode,
    String? accent,
    bool? dynamicColor,
    String? language,
    bool? showActivityLogEntry,
    ProxyMode? proxyMode,
    int? mixedPort,
    bool? allowLan,
    int? clashApiPort,
    bool? fakeIp,
    bool? ipv6,
    bool? tunEnabled,
    int? tunMtu,
    bool? tunStrictRoute,
    bool? systemProxy,
    bool? autoConnect,
    bool? powerSaver,
    bool? minimizeToTray,
    bool? launchAtStartup,
    String? remoteDnsId,
    String? directDnsId,
    String? remoteDnsCustom,
    String? directDnsCustom,
    bool? strictDns,
    String? delayTestUrl,
    List<String>? delayTestUrls,
    String? selectedNodeTag,
    String? selectedScope,
    bool clearSelectedNode = false,
    RouteTarget? finalTarget,
    bool? useRuleSets,
    String? perAppMode,
    List<String>? perAppList,
    bool? perAppBuiltInRules,
    bool? notifyShowSpeed,
    bool? notifyShowNode,
    bool? tailscaleEnabled,
    String? tailscaleAuthKey,
    String? tailscaleControlUrl,
    String? tailscaleHostname,
    String? tailscaleExitNode,
    bool? tailscaleAcceptRoutes,
    String? updateFeedUrl,
    bool? autoCheckUpdate,
    String? dismissedUpdateVersion,
    int? lastUpdateCheckEpochMs,
    String? webDavUrl,
    String? webDavUsername,
    String? webDavPassword,
    String? syncConflictPolicy,
    int? backupRetentionCount,
    int? lastSyncEpochMs,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      accent: accent ?? this.accent,
      dynamicColor: dynamicColor ?? this.dynamicColor,
      language: language ?? this.language,
      showActivityLogEntry: showActivityLogEntry ?? this.showActivityLogEntry,
      proxyMode: proxyMode ?? this.proxyMode,
      mixedPort: mixedPort ?? this.mixedPort,
      allowLan: allowLan ?? this.allowLan,
      clashApiPort: clashApiPort ?? this.clashApiPort,
      fakeIp: fakeIp ?? this.fakeIp,
      ipv6: ipv6 ?? this.ipv6,
      tunEnabled: tunEnabled ?? this.tunEnabled,
      tunMtu: tunMtu ?? this.tunMtu,
      tunStrictRoute: tunStrictRoute ?? this.tunStrictRoute,
      systemProxy: systemProxy ?? this.systemProxy,
      autoConnect: autoConnect ?? this.autoConnect,
      powerSaver: powerSaver ?? this.powerSaver,
      minimizeToTray: minimizeToTray ?? this.minimizeToTray,
      launchAtStartup: launchAtStartup ?? this.launchAtStartup,
      remoteDnsId: remoteDnsId ?? this.remoteDnsId,
      directDnsId: directDnsId ?? this.directDnsId,
      remoteDnsCustom: remoteDnsCustom ?? this.remoteDnsCustom,
      directDnsCustom: directDnsCustom ?? this.directDnsCustom,
      strictDns: strictDns ?? this.strictDns,
      delayTestUrl: delayTestUrl ?? this.delayTestUrl,
      delayTestUrls: delayTestUrls ?? this.delayTestUrls,
      selectedNodeTag: clearSelectedNode
          ? null
          : (selectedNodeTag ?? this.selectedNodeTag),
      selectedScope: clearSelectedNode
          ? ''
          : (selectedScope ?? this.selectedScope),
      finalTarget: finalTarget ?? this.finalTarget,
      useRuleSets: useRuleSets ?? this.useRuleSets,
      perAppMode: perAppMode ?? this.perAppMode,
      perAppList: perAppList ?? this.perAppList,
      perAppBuiltInRules: perAppBuiltInRules ?? this.perAppBuiltInRules,
      notifyShowSpeed: notifyShowSpeed ?? this.notifyShowSpeed,
      notifyShowNode: notifyShowNode ?? this.notifyShowNode,
      tailscaleEnabled: tailscaleEnabled ?? this.tailscaleEnabled,
      tailscaleAuthKey: tailscaleAuthKey ?? this.tailscaleAuthKey,
      tailscaleControlUrl: tailscaleControlUrl ?? this.tailscaleControlUrl,
      tailscaleHostname: tailscaleHostname ?? this.tailscaleHostname,
      tailscaleExitNode: tailscaleExitNode ?? this.tailscaleExitNode,
      tailscaleAcceptRoutes:
          tailscaleAcceptRoutes ?? this.tailscaleAcceptRoutes,
      updateFeedUrl: updateFeedUrl ?? this.updateFeedUrl,
      autoCheckUpdate: autoCheckUpdate ?? this.autoCheckUpdate,
      dismissedUpdateVersion:
          dismissedUpdateVersion ?? this.dismissedUpdateVersion,
      lastUpdateCheckEpochMs:
          lastUpdateCheckEpochMs ?? this.lastUpdateCheckEpochMs,
      webDavUrl: webDavUrl ?? this.webDavUrl,
      webDavUsername: webDavUsername ?? this.webDavUsername,
      webDavPassword: webDavPassword ?? this.webDavPassword,
      syncConflictPolicy: syncConflictPolicy ?? this.syncConflictPolicy,
      backupRetentionCount: backupRetentionCount ?? this.backupRetentionCount,
      lastSyncEpochMs: lastSyncEpochMs ?? this.lastSyncEpochMs,
    );
  }

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode,
    'accent': accent,
    'dynamicColor': dynamicColor,
    'language': language,
    'showActivityLogEntry': showActivityLogEntry,
    'proxyMode': proxyMode.name,
    'mixedPort': mixedPort,
    'allowLan': allowLan,
    'clashApiPort': clashApiPort,
    'fakeIp': fakeIp,
    'ipv6': ipv6,
    'tunEnabled': tunEnabled,
    'tunMtu': tunMtu,
    'tunStrictRoute': tunStrictRoute,
    'systemProxy': systemProxy,
    'autoConnect': autoConnect,
    'powerSaver': powerSaver,
    'minimizeToTray': minimizeToTray,
    'launchAtStartup': launchAtStartup,
    'remoteDnsId': remoteDnsId,
    'directDnsId': directDnsId,
    'remoteDnsCustom': remoteDnsCustom,
    'directDnsCustom': directDnsCustom,
    'strictDns': strictDns,
    'delayTestUrl': delayTestUrl,
    'delayTestUrls': delayTestUrls,
    if (selectedNodeTag != null) 'selectedNodeTag': selectedNodeTag,
    if (selectedScope.isNotEmpty) 'selectedScope': selectedScope,
    'finalTarget': finalTarget.toJson(),
    'useRuleSets': useRuleSets,
    'perAppMode': perAppMode,
    'perAppList': perAppList,
    'perAppBuiltInRules': perAppBuiltInRules,
    'notifyShowSpeed': notifyShowSpeed,
    'notifyShowNode': notifyShowNode,
    'tailscaleEnabled': tailscaleEnabled,
    'tailscaleAuthKey': tailscaleAuthKey,
    'tailscaleControlUrl': tailscaleControlUrl,
    'tailscaleHostname': tailscaleHostname,
    'tailscaleExitNode': tailscaleExitNode,
    'tailscaleAcceptRoutes': tailscaleAcceptRoutes,
    'updateFeedUrl': updateFeedUrl,
    'autoCheckUpdate': autoCheckUpdate,
    'dismissedUpdateVersion': dismissedUpdateVersion,
    'lastUpdateCheckEpochMs': lastUpdateCheckEpochMs,
    'webDavUrl': webDavUrl,
    'webDavUsername': webDavUsername,
    'webDavPassword': webDavPassword,
    'syncConflictPolicy': syncConflictPolicy,
    'backupRetentionCount': backupRetentionCount,
    'lastSyncEpochMs': lastSyncEpochMs,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final modeName = json['proxyMode'] as String? ?? 'rule';
    final delayUrls = <String>[];
    final rawDelayUrls = json['delayTestUrls'];
    if (rawDelayUrls is List) {
      for (final raw in rawDelayUrls) {
        final value = raw.toString().trim();
        if (value.isNotEmpty && !delayUrls.contains(value)) {
          delayUrls.add(value);
        }
      }
    }
    var activeDelayUrl = (json['delayTestUrl'] as String?)?.trim() ?? '';
    if (delayUrls.isEmpty) {
      delayUrls.addAll(defaultDelayTestUrls);
      if (activeDelayUrl.isEmpty ||
          activeDelayUrl == legacyDefaultDelayTestUrl) {
        activeDelayUrl = defaultDelayTestUrl;
      }
    } else if (activeDelayUrl.isEmpty) {
      activeDelayUrl = delayUrls.first;
    }
    if (!delayUrls.contains(activeDelayUrl)) {
      delayUrls.add(activeDelayUrl);
    }
    return AppSettings(
      themeMode: json['themeMode'] as String? ?? 'system',
      accent: _migrateAccent(json['accent'] as String?),
      dynamicColor: json['dynamicColor'] as bool? ?? true,
      language: json['language'] as String? ?? 'zh',
      showActivityLogEntry: json['showActivityLogEntry'] as bool? ?? true,
      proxyMode: ProxyMode.values.firstWhere(
        (e) => e.name == modeName,
        orElse: () => ProxyMode.rule,
      ),
      mixedPort: (json['mixedPort'] as num?)?.toInt() ?? 7890,
      allowLan: json['allowLan'] as bool? ?? false,
      clashApiPort: (json['clashApiPort'] as num?)?.toInt() ?? 9090,
      fakeIp: json['fakeIp'] as bool? ?? true,
      ipv6: json['ipv6'] as bool? ?? false,
      tunEnabled: json['tunEnabled'] as bool? ?? false,
      tunMtu: ((json['tunMtu'] as num?)?.toInt() ?? 1500).clamp(1280, 9000),
      tunStrictRoute: json['tunStrictRoute'] as bool? ?? true,
      systemProxy: json['systemProxy'] as bool? ?? true,
      autoConnect: json['autoConnect'] as bool? ?? false,
      powerSaver: json['powerSaver'] as bool? ??
          json['backgroundReleaseUi'] as bool? ??
          false,
      minimizeToTray: json['minimizeToTray'] as bool? ?? true,
      launchAtStartup: json['launchAtStartup'] as bool? ?? false,
      remoteDnsId: json['remoteDnsId'] as String? ?? 'cloudflare',
      directDnsId: json['directDnsId'] as String? ?? 'ali',
      remoteDnsCustom: json['remoteDnsCustom'] as String? ?? '',
      directDnsCustom: json['directDnsCustom'] as String? ?? '',
      strictDns: json['strictDns'] as bool? ?? false,
      delayTestUrl: activeDelayUrl,
      delayTestUrls: delayUrls,
      selectedNodeTag: json['selectedNodeTag'] as String?,
      selectedScope: (json['selectedScope'] as String? ?? '').trim(),
      finalTarget: RouteTarget.fromJson(
        json['finalTarget'] == null
            ? null
            : Map<String, dynamic>.from(json['finalTarget'] as Map),
      ),
      useRuleSets: json['useRuleSets'] as bool? ?? true,
      perAppMode: json['perAppMode'] as String? ?? 'off',
      perAppList:
          (json['perAppList'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      perAppBuiltInRules: json['perAppBuiltInRules'] as bool? ?? true,
      notifyShowSpeed: json['notifyShowSpeed'] as bool? ?? true,
      notifyShowNode: json['notifyShowNode'] as bool? ?? true,
      tailscaleEnabled: json['tailscaleEnabled'] as bool? ?? false,
      tailscaleAuthKey: json['tailscaleAuthKey'] as String? ?? '',
      tailscaleControlUrl: json['tailscaleControlUrl'] as String? ?? '',
      tailscaleHostname: json['tailscaleHostname'] as String? ?? '',
      tailscaleExitNode: json['tailscaleExitNode'] as String? ?? '',
      tailscaleAcceptRoutes: json['tailscaleAcceptRoutes'] as bool? ?? false,
      updateFeedUrl:
          json['updateFeedUrl'] as String? ??
          const String.fromEnvironment('ROUTA_UPDATE_URL'),
      autoCheckUpdate: json['autoCheckUpdate'] as bool? ?? true,
      dismissedUpdateVersion: json['dismissedUpdateVersion'] as String? ?? '',
      lastUpdateCheckEpochMs:
          (json['lastUpdateCheckEpochMs'] as num?)?.toInt() ?? 0,
      webDavUrl: json['webDavUrl'] as String? ?? '',
      webDavUsername: json['webDavUsername'] as String? ?? '',
      webDavPassword: json['webDavPassword'] as String? ?? '',
      syncConflictPolicy: ((json['syncConflictPolicy'] as String?) == 'manual')
          ? 'manual'
          : 'timestamp',
      backupRetentionCount:
          ((json['backupRetentionCount'] as num?)?.toInt() ?? 5).clamp(1, 100),
      lastSyncEpochMs: (json['lastSyncEpochMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Normalizes legacy/removed accent keys. `obsidian` was the old default and
/// rendered as an accidental blue-gray, so it migrates to Google Blue.
String _migrateAccent(String? raw) {
  if (raw == null || raw.isEmpty || raw == 'obsidian') return 'cobalt';
  return raw;
}
