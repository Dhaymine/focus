import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/preferences_provider.dart';
import 'ambient_sounds.dart';

const _key = 'ambient_volumes';

class AmbientState {
  const AmbientState({
    this.active = const {},
    this.volumes = const {},
  });

  /// Sounds playing right now.
  final Set<String> active;

  /// Remembered level of each sound (0 to 1).
  final Map<String, double> volumes;

  double volumeOf(String id) => volumes[id] ?? 0.5;

  AmbientState copyWith({Set<String>? active, Map<String, double>? volumes}) =>
      AmbientState(
        active: active ?? this.active,
        volumes: volumes ?? this.volumes,
      );
}

/// Several ambient sounds can play at once, each with its own player and level.
class AmbientController extends Notifier<AmbientState> {
  final Map<String, AudioPlayer> _players = {};

  @override
  AmbientState build() {
    ref.onDispose(() {
      for (final p in _players.values) {
        p.dispose();
      }
      _players.clear();
    });
    final raw = ref.read(sharedPreferencesProvider).getString(_key);
    final volumes = <String, double>{};
    if (raw != null) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        for (final e in m.entries) {
          final v = (e.value as num?)?.toDouble();
          if (v != null) volumes[e.key] = v.clamp(0.0, 1.0);
        }
      } catch (_) {
        // Ignore corrupted data and use defaults.
      }
    }
    return AmbientState(volumes: volumes);
  }

  void _saveVolumes() {
    ref
        .read(sharedPreferencesProvider)
        .setString(_key, jsonEncode(state.volumes));
  }

  /// Returns false when a sound could not be started.
  Future<bool> toggle(String id) async {
    if (state.active.contains(id)) {
      await _stop(id);
      return true;
    }
    return _start(id);
  }

  Future<bool> _start(String id) async {
    try {
      final path = await AmbientSounds.ensureFile(id);
      if (path == null) return false;
      var player = _players[id];
      if (player == null) {
        player = AudioPlayer();
        _players[id] = player;
        try {
          // Do not steal audio focus, so alarms and other ambient sounds mix.
          await player.setAudioContext(AudioContext(
            android: AudioContextAndroid(audioFocus: AndroidAudioFocus.none),
            iOS: AudioContextIOS(
              category: AVAudioSessionCategory.playback,
              options: {AVAudioSessionOptions.mixWithOthers},
            ),
          ));
        } catch (_) {
          // Platform without audio contexts; default behaviour is used.
        }
        await player.setReleaseMode(ReleaseMode.loop);
      }
      await player.setVolume(state.volumeOf(id));
      await player.play(DeviceFileSource(path));
      state = state.copyWith(active: {...state.active, id});
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _stop(String id) async {
    try {
      await _players[id]?.stop();
    } catch (_) {
      // Already stopped.
    }
    state = state.copyWith(active: {...state.active}..remove(id));
  }

  Future<void> stopAll() async {
    for (final id in state.active.toList()) {
      await _stop(id);
    }
  }

  Future<void> setVolume(String id, double v) async {
    final value = v.clamp(0.0, 1.0);
    state = state.copyWith(volumes: {...state.volumes, id: value});
    _saveVolumes();
    try {
      await _players[id]?.setVolume(value);
    } catch (_) {
      // Player not ready; the level is applied on the next start.
    }
  }
}

final ambientProvider =
    NotifierProvider<AmbientController, AmbientState>(AmbientController.new);
