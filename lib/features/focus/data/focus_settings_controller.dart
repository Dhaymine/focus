import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/services/preferences_provider.dart';
import '../domain/focus_models.dart';

const _key = 'focus_settings';
const _uuid = Uuid();

class FocusSettingsController extends Notifier<FocusSettings> {
  @override
  FocusSettings build() {
    final raw = ref.read(sharedPreferencesProvider).getString(_key);
    if (raw == null) return const FocusSettings();
    try {
      return FocusSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const FocusSettings();
    }
  }

  Future<void> _save(FocusSettings s) async {
    state = s;
    await ref
        .read(sharedPreferencesProvider)
        .setString(_key, jsonEncode(s.toJson()));
  }

  Future<String> addProfile(String name) async {
    final id = _uuid.v4();
    final profile = FocusProfile(id: id, name: name);
    await _save(state.copyWith(
      profiles: [...state.profiles, profile],
      activeProfileId: state.activeProfileId ?? id,
    ));
    return id;
  }

  Future<void> renameProfile(String id, String name) => _save(state.copyWith(
        profiles: [
          for (final p in state.profiles)
            if (p.id == id) p.copyWith(name: name) else p,
        ],
      ));

  Future<void> deleteProfile(String id) async {
    final remaining = state.profiles.where((p) => p.id != id).toList();
    final active = state.activeProfileId == id
        ? (remaining.isEmpty ? null : remaining.first.id)
        : state.activeProfileId;
    await _save(state.copyWith(
      profiles: remaining,
      activeProfileId: active,
      clearActive: active == null,
    ));
  }

  Future<void> setActive(String id) =>
      _save(state.copyWith(activeProfileId: id));

  Future<void> setItems(
    String id,
    List<BlockedApp> apps,
    List<String> sites,
  ) =>
      _save(state.copyWith(
        profiles: [
          for (final p in state.profiles)
            if (p.id == id) p.copyWith(apps: apps, sites: sites) else p,
        ],
      ));

  Future<void> setAuto(bool v) => _save(state.copyWith(autoWithPomodoro: v));
  Future<void> setBlockBreaks(bool v) =>
      _save(state.copyWith(blockBreaks: v));
  Future<void> setLockApps(bool v) => _save(state.copyWith(lockApps: v));
  Future<void> setStrict(bool v) => _save(state.copyWith(strictMode: v));
  Future<void> setStrictLockSettings(bool v) =>
      _save(state.copyWith(strictLockSettings: v));
}

final focusSettingsProvider =
    NotifierProvider<FocusSettingsController, FocusSettings>(
        FocusSettingsController.new);
