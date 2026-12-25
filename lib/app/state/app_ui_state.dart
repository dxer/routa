import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/app_ui_state.dart';
import '../../core/storage/app_repository.dart';
import 'app_controller.dart';

/// Small persistence wrapper for shell/navigation state. Writes are
/// asynchronous and serialized inside [AppRepository]; UI never blocks on it.
class AppUiStateStore {
  AppUiStateStore(this._repo) : _state = _repo.loadUiState();

  final AppRepository _repo;
  AppUiState _state;

  AppUiState get state => _state;

  void setTab(int tab) {
    final next = tab.clamp(0, 2);
    if (_state.tab == next) return;
    _state = _state.copyWith(tab: next);
    unawaited(_repo.saveUiState(_state));
  }

  void setSettingsCategory(int category) {
    final next = category.clamp(0, 3);
    if (_state.settingsCategory == next) return;
    _state = _state.copyWith(settingsCategory: next);
    unawaited(_repo.saveUiState(_state));
  }

  void setRoutes(List<String> routes) {
    final cleaned = <String>[];
    for (final name in routes) {
      if (name.isNotEmpty && !cleaned.contains(name)) cleaned.add(name);
    }
    if (listEquals(_state.routes, cleaned)) return;
    _state = _state.copyWith(routes: cleaned);
    unawaited(_repo.saveUiState(_state));
  }
}

final appUiStateProvider = Provider<AppUiStateStore>(
  (ref) => AppUiStateStore(ref.watch(repositoryProvider)),
);
