import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/state/app_controller.dart';
import '../../../app/theme/routa_theme.dart';
import '../../../app/widgets/routa_widgets.dart';
import '../../../core/engine/android_vpn_channel.dart';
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
    _applyBuiltInRuleIfEnabled();
  }

  List<String> _mergeBuiltIns(List<String> selected) {
    final installed = _apps.map((app) => app.packageName).toSet();
    return mergeBuiltInAppSelection(
      selected: selected,
      installedPackages: installed,
      rule: builtInAppRule,
    );
  }

  /// Adds installed built-in packages when include mode is active and the
  /// built-in rules switch is on. Never drops existing user selections.
  int _applyBuiltInRuleIfEnabled() {
    final settings = ref.read(appControllerProvider).settings;
    if (!settings.perAppBuiltInRules) return 0;
    if (settings.perAppMode != 'include') return 0;
    final next = _mergeBuiltIns(settings.perAppList);
    final added = next.length - settings.perAppList.length;
    if (added <= 0) return 0;
    updateSettings(ref, settings.copyWith(perAppList: next));
    return added;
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
      var nextSettings = settings.copyWith(perAppMode: next);
      if (next == 'include' && settings.perAppBuiltInRules) {
        nextSettings = nextSettings.copyWith(
          perAppList: _mergeBuiltIns(settings.perAppList),
        );
      }
      updateSettings(ref, nextSettings);
    }

    void setBuiltInRules(bool value) {
      hapticSelect();
      final current = ref.read(appControllerProvider).settings;
      var nextSettings = current.copyWith(perAppBuiltInRules: value);
      var added = 0;
      if (value && current.perAppMode == 'include') {
        final merged = _mergeBuiltIns(current.perAppList);
        added = merged.length - current.perAppList.length;
        nextSettings = nextSettings.copyWith(perAppList: merged);
      }
      updateSettings(ref, nextSettings);
      if (value) {
        showSettingsSnack(
          context,
          added > 0
              ? context.l10n.added_arg0_built_in_apps_a84583(l10nArg(added))
              : context.l10n.built_in_rules_on_8c5325,
        );
      } else {
        showSettingsSnack(
          context,
          context.l10n.built_in_rules_off_selection_kept_d62db6,
        );
      }
    }

    String builtInSubtitle() {
      if (_loading) {
        return context.l10n.matching_installed_apps_98aaf4;
      }
      if (!settings.perAppBuiltInRules) {
        return context.l10n.off_built_in_apps_are_not_added_auto_512751;
      }
      final installedCount = countInstalledBuiltInApps(
        installedPackages: installedPackages,
        rule: builtInAppRule,
      );
      if (installedCount == 0) {
        return context.l10n.no_installed_built_in_apps_found_a30bd1;
      }
      final pendingCount = countPendingBuiltInApps(
        selected: selected,
        installedPackages: installedPackages,
        rule: builtInAppRule,
      );
      if (pendingCount == 0) {
        return context.l10n.all_arg0_installed_built_in_apps_inc_ada648(l10nArg(installedCount));
      }
      return context.l10n.arg0_installed_arg1_selected_7dc111(l10nArg(installedCount), l10nArg(installedCount - pendingCount));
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
          SectionHeader(title: context.l10n.mode_980649),
          SettingsGroup(
            children: [
              RoutaChoiceRow(
                icon: Icons.power_settings_new_rounded,
                title: context.l10n.off_4b212d,
                subtitle: context.l10n.every_app_follows_the_routing_rules_7f5c9e,
                selected: mode == 'off',
                onTap: () => setMode('off'),
              ),
              RoutaChoiceRow(
                icon: Icons.call_split_rounded,
                title: context.l10n.bypass_selected_apps_5d5446,
                subtitle: context.l10n.selected_apps_skip_the_proxy_1c672e,
                selected: mode == 'exclude',
                onTap: () => setMode('exclude'),
              ),
              RoutaChoiceRow(
                icon: Icons.apps_rounded,
                title: context.l10n.proxy_selected_apps_only_559534,
                subtitle: context.l10n.only_selected_apps_use_the_proxy_5d25e8,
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
                      context.l10n.choose_a_mode_above_to_pick_apps_you_1fece2,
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
              SectionHeader(title: context.l10n.built_in_rules_335793),
              SettingsGroup(
                children: [
                  SettingRow(
                    icon: Icons.public_rounded,
                    title: context.l10n.built_in_apps_title,
                    subtitle: builtInSubtitle(),
                    trailing: Switch(
                      value: settings.perAppBuiltInRules,
                      onChanged: setBuiltInRules,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.arg0_apps_selected_4fede6(l10nArg(selected.length)),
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
                      hapticSelect();
                      final cleared =
                          mode == 'include' && settings.perAppBuiltInRules
                          ? _mergeBuiltIns(const [])
                          : const <String>[];
                      updateSettings(
                        ref,
                        settings.copyWith(perAppList: cleared),
                      );
                      if (cleared.isNotEmpty) {
                        showSettingsSnack(
                          context,
                          context.l10n.cleared_manual_apps_built_in_apps_ke_5165d5,
                        );
                      }
                    },
                    child: Text(context.l10n.clear_f6a352),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: context.l10n.search_apps_6039dc,
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: p.textSecondary,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: context.l10n.clear_ee45e4,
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
                  label: Text(context.l10n.selected_c2fef0),
                  selected: _onlySelected,
                  onSelected: (v) => setState(() => _onlySelected = v),
                  showCheckmark: false,
                ),
                FilterChip(
                  label: Text(context.l10n.show_system_apps_10143a),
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
      title: context.l10n.per_app_proxy_3617fe,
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
                      ? context.l10n.no_matching_apps_b81def
                      : context.l10n.no_apps_to_show_60b12c,
                  description: _onlySelected
                      ? context.l10n.change_the_filter_or_select_more_app_e2cdd0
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
