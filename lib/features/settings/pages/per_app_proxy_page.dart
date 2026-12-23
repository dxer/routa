import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/state/app_controller.dart';
import '../../../app/theme/routa_theme.dart';
import '../../../app/widgets/routa_widgets.dart';
import '../../../core/engine/android_vpn_channel.dart';
import '../../../core/models/app_settings.dart';
import '../../../core/models/builtin_app_rules.dart';
import 'settings_common.dart';

const int _maxCachedAppIcons = 160;
final Map<String, Uint8List?> _appIconCache = {};
final Map<String, Future<Uint8List?>> _appIconPending = {};

Future<Uint8List?> _loadAppIcon(String packageName) {
  if (_appIconCache.containsKey(packageName)) {
    final cached = _appIconCache.remove(packageName);
    _appIconCache[packageName] = cached; // refresh LRU position
    return Future.value(cached);
  }
  return _appIconPending.putIfAbsent(packageName, () async {
    try {
      final bytes = await AndroidVpnChannel.getAppIcon(packageName);
      _appIconCache[packageName] = bytes;
      while (_appIconCache.length > _maxCachedAppIcons) {
        _appIconCache.remove(_appIconCache.keys.first);
      }
      return bytes;
    } finally {
      _appIconPending.remove(packageName);
    }
  });
}

class _AppIcon extends StatelessWidget {
  const _AppIcon({required this.packageName});
  final String packageName;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return FutureBuilder<Uint8List?>(
      future: _loadAppIcon(packageName),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes != null && bytes.isNotEmpty) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              bytes,
              width: 42,
              height: 42,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          );
        }
        return Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: p.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            Icons.android_rounded,
            size: 22,
            color: snapshot.connectionState == ConnectionState.waiting
                ? p.borderStrong
                : p.textSecondary,
          ),
        );
      },
    );
  }
}

class PerAppProxyPage extends ConsumerStatefulWidget {
  const PerAppProxyPage({super.key});

  @override
  ConsumerState<PerAppProxyPage> createState() => _PerAppProxyPageState();
}

class _PerAppProxyPageState extends ConsumerState<PerAppProxyPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<AndroidAppInfo> _apps = const [];
  bool _loading = true;
  String _query = '';
  bool _onlySelected = false;
  bool _showSystem = false;

  @override
  void initState() {
    super.initState();
    _loadApps();
  }

  Future<void> _loadApps() async {
    final apps = await AndroidVpnChannel.getInstalledApps();
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _loading = false;
    });
  }

  void _importBuiltInRule(AppSettings settings, BuiltInAppRule rule) {
    final installed = _apps.map((app) => app.packageName).toSet();
    final next = mergeBuiltInAppSelection(
      selected: settings.perAppList,
      installedPackages: installed,
      rule: rule,
    );
    final added = next.length - settings.perAppList.length;
    if (added <= 0) {
      final matched = countInstalledBuiltInApps(
        installedPackages: installed,
        rule: rule,
      );
      showSettingsSnack(
        context,
        matched == 0
            ? tr(
                '未检测到已安装的常用代理应用',
                'No installed common proxy apps found',
              )
            : tr(
                '常用代理应用已全部加入白名单',
                'All common proxy apps are already added',
              ),
      );
      return;
    }
    hapticSelect();
    updateSettings(ref, settings.copyWith(perAppList: next));
    showSettingsSnack(
      context,
      trArgs('已一键导入 {0} 个常用应用', 'Added {0} common apps', [added]),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final cache = PaintingBinding.instance.imageCache;
      cache.clear();
      cache.clearLiveImages();
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final settings = ref.watch(appControllerProvider.select((s) => s.settings));
    final selected = settings.perAppList.toSet();
    final mode = settings.perAppMode;
    final enabled = mode != 'off';
    final q = _query.trim().toLowerCase();

    final installedPackages = _apps.map((app) => app.packageName).toSet();
    final visible = sortAppsSelectedFirst(
      _apps.where((app) {
        final isSelected = selected.contains(app.packageName);
        if (app.isSystem && !_showSystem && !isSelected) return false;
        if (_onlySelected && !isSelected) return false;
        if (q.isEmpty) return true;
        return app.label.toLowerCase().contains(q) ||
            app.packageName.toLowerCase().contains(q);
      }).toList(),
      selected,
    );

    void setMode(String next) {
      if (next == mode) return;
      hapticSelect();
      updateSettings(ref, settings.copyWith(perAppMode: next));
    }

    void toggleApp(String packageName) {
      hapticSelect();
      final next = List<String>.of(settings.perAppList);
      if (!next.remove(packageName)) next.add(packageName);
      updateSettings(ref, settings.copyWith(perAppList: next));
    }

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: tr('模式', 'Mode')),
          SettingsGroup(
            children: [
              RoutaChoiceRow(
                icon: Icons.power_settings_new_rounded,
                title: tr('关闭', 'Off'),
                subtitle: tr(
                  '所有应用遵循当前分流规则',
                  'Every app follows the routing rules',
                ),
                selected: mode == 'off',
                onTap: () => setMode('off'),
              ),
              RoutaChoiceRow(
                icon: Icons.call_split_rounded,
                title: tr('绕过所选应用', 'Bypass selected apps'),
                subtitle: tr('所选应用不经过代理', 'Selected apps skip the proxy'),
                selected: mode == 'exclude',
                onTap: () => setMode('exclude'),
              ),
              RoutaChoiceRow(
                icon: Icons.apps_rounded,
                title: tr('仅代理所选应用', 'Proxy selected apps only'),
                subtitle: tr('只有所选应用经过代理', 'Only selected apps use the proxy'),
                selected: mode == 'include',
                onTap: () => setMode('include'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (!enabled)
            RoutaCard(
              padding: const EdgeInsets.all(20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.accentSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 20,
                      color: p.accent,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      tr(
                        '选择一种分流模式后，可在下方挑选应用；已选列表会一直保留。',
                        'Choose a mode above to pick apps. Your selection is kept when toggling off.',
                      ),
                      style: TextStyle(
                        fontSize: 13.5,
                        color: p.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else ...[
            if (mode == 'include') ...[
              SectionHeader(title: tr('内置规则', 'Built-in rules')),
              for (final rule in builtInAppRules) ...[
                _BuiltInAppCard(
                  rule: rule,
                  loading: _loading,
                  installedCount: countInstalledBuiltInApps(
                    installedPackages: installedPackages,
                    rule: rule,
                  ),
                  pendingCount: countPendingBuiltInApps(
                    selected: selected,
                    installedPackages: installedPackages,
                    rule: rule,
                  ),
                  onImport: () => _importBuiltInRule(settings, rule),
                ),
                const SizedBox(height: 10),
              ],
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    trArgs('已选 {0} 个应用', '{0} apps selected', [
                      selected.length,
                    ]),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: p.text,
                    ),
                  ),
                ),
                if (selected.isNotEmpty)
                  TextButton(
                    onPressed: () {
                      updateSettings(
                        ref,
                        settings.copyWith(perAppList: const []),
                      );
                    },
                    child: Text(tr('清除选择', 'Clear')),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: tr('搜索应用', 'Search apps'),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: tr('清除', 'Clear'),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: p.textSecondary,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterChip(
                  label: Text(tr('已选', 'Selected')),
                  selected: _onlySelected,
                  onSelected: (v) => setState(() => _onlySelected = v),
                  showCheckmark: false,
                ),
                FilterChip(
                  label: Text(tr('显示系统应用', 'Show system apps')),
                  selected: _showSystem,
                  onSelected: (v) => setState(() => _showSystem = v),
                  showCheckmark: false,
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );

    return RoutaSubpageScaffold(
      title: tr('分应用代理', 'Per-app proxy'),
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: header),
          if (enabled)
            if (_loading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else if (visible.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: _query.isNotEmpty
                      ? Icons.search_off_rounded
                      : Icons.apps_outlined,
                  title: _query.isNotEmpty
                      ? tr('没有匹配的应用', 'No matching apps')
                      : tr('没有可显示的应用', 'No apps to show'),
                  description: _onlySelected
                      ? tr(
                          '切换筛选条件或选择更多应用',
                          'Change the filter or select more apps',
                        )
                      : '',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                sliver: SliverList.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final app = visible[index];
                    final isSelected = selected.contains(app.packageName);
                    final isFirst = index == 0;
                    final isLast = index == visible.length - 1;
                    return ClipRRect(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(isFirst ? 24 : 0),
                        bottom: Radius.circular(isLast ? 24 : 0),
                      ),
                      child: Material(
                        color: p.surface,
                        child: Column(
                          children: [
                            InkWell(
                              onTap: () => toggleApp(app.packageName),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  14,
                                  10,
                                  6,
                                  10,
                                ),
                                child: Row(
                                  children: [
                                    _AppIcon(packageName: app.packageName),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            app.label,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w500,
                                              color: p.text,
                                            ),
                                          ),
                                          const SizedBox(height: 1),
                                          Text(
                                            app.packageName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: p.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Checkbox(
                                      value: isSelected,
                                      onChanged: (_) =>
                                          toggleApp(app.packageName),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (!isLast)
                              Divider(
                                height: 1,
                                indent: 70,
                                endIndent: 8,
                                color: p.border,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              )
          else
            const SliverToBoxAdapter(child: SizedBox(height: 8)),
        ],
      ),
    );
  }
}


class _BuiltInAppCard extends StatelessWidget {
  const _BuiltInAppCard({
    required this.rule,
    required this.loading,
    required this.installedCount,
    required this.pendingCount,
    required this.onImport,
  });

  final BuiltInAppRule rule;
  final bool loading;
  final int installedCount;
  final int pendingCount;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final canImport = !loading && pendingCount > 0;
    final String subtitle;
    if (loading) {
      subtitle = tr('正在匹配已安装应用…', 'Matching installed apps…');
    } else if (installedCount == 0) {
      subtitle = tr(
        '未检测到已安装的常用代理应用',
        'No installed common proxy apps found',
      );
    } else if (pendingCount == 0) {
      subtitle = trArgs(
        '已全部加入白名单（{0} 个）',
        'All added to whitelist ({0})',
        [installedCount],
      );
    } else {
      subtitle = trArgs(
        '本机已安装 {0} 个常用应用，可一键加入白名单',
        '{0} installed common apps can be added at once',
        [installedCount],
      );
    }
    final buttonLabel = loading
        ? tr('正在读取…', 'Loading…')
        : (pendingCount == 0 && installedCount > 0
              ? tr('已全部导入', 'All added')
              : tr('一键导入', 'Import all'));
    return RoutaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: p.accentSoft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.public_rounded,
                  size: 20,
                  color: p.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(rule.titleZh, rule.titleEn),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: p.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          RoutaButton(
            label: buttonLabel,
            icon: canImport ? Icons.playlist_add_rounded : null,
            compact: true,
            expand: true,
            onPressed: canImport ? onImport : null,
          ),
        ],
      ),
    );
  }
}
