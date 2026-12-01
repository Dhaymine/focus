import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/preferences_provider.dart';

const _key = 'slot_presets';

/// A remembered activity name with its color.
class ColorPreset {
  const ColorPreset(this.name, this.value);

  final String name;
  final int value;

  Color get color => Color(value);

  Map<String, dynamic> toJson() => {'n': name, 'c': value};

  static ColorPreset? tryFromJson(dynamic j) {
    try {
      final m = j as Map;
      return ColorPreset(m['n'] as String, (m['c'] as num).toInt());
    } catch (_) {
      return null;
    }
  }
}

class SlotPresetsController extends Notifier<List<ColorPreset>> {
  @override
  List<ColorPreset> build() {
    final raw = ref.read(sharedPreferencesProvider).getString(_key);
    final out = <ColorPreset>[];
    if (raw != null) {
      try {
        for (final e in jsonDecode(raw) as List) {
          final p = ColorPreset.tryFromJson(e);
          if (p != null) out.add(p);
        }
      } catch (_) {
        // Corrupted data: start empty.
      }
    }
    return out;
  }

  ColorPreset? find(String name) {
    final n = name.trim().toLowerCase();
    if (n.isEmpty) return null;
    for (final p in state) {
      if (p.name.toLowerCase() == n) return p;
    }
    return null;
  }

  Future<void> _save(List<ColorPreset> list) async {
    state = list;
    await ref
        .read(sharedPreferencesProvider)
        .setString(_key, jsonEncode(list.map((e) => e.toJson()).toList()));
  }

  /// Adds the name or updates its color.
  Future<void> remember(String name, int value) {
    final n = name.trim();
    if (n.isEmpty) return Future.value();
    final rest = state.where((p) => p.name.toLowerCase() != n.toLowerCase());
    return _save([...rest, ColorPreset(n, value)]);
  }

  Future<void> remove(String name) => _save(
      state.where((p) => p.name.toLowerCase() != name.toLowerCase()).toList());
}

final slotPresetsProvider =
    NotifierProvider<SlotPresetsController, List<ColorPreset>>(
        SlotPresetsController.new);
