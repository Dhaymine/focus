/// An app (Android package name) or a program (Windows .exe path) to block.
class BlockedApp {
  const BlockedApp({required this.id, required this.name});

  final String id;
  final String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  static BlockedApp? tryFromJson(dynamic j) {
    try {
      final m = j as Map;
      return BlockedApp(id: m['id'] as String, name: m['name'] as String);
    } catch (_) {
      return null;
    }
  }
}

class FocusProfile {
  const FocusProfile({
    required this.id,
    required this.name,
    this.apps = const [],
  });

  final String id;
  final String name;
  final List<BlockedApp> apps;

  FocusProfile copyWith({String? name, List<BlockedApp>? apps}) =>
      FocusProfile(
        id: id,
        name: name ?? this.name,
        apps: apps ?? this.apps,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'apps': apps.map((a) => a.toJson()).toList(),
      };

  static FocusProfile? tryFromJson(dynamic j) {
    try {
      final m = j as Map;
      final apps = <BlockedApp>[];
      for (final item in (m['apps'] as List? ?? const [])) {
        final a = BlockedApp.tryFromJson(item);
        if (a != null) apps.add(a);
      }
      return FocusProfile(
        id: m['id'] as String,
        name: m['name'] as String,
        apps: apps,
      );
    } catch (_) {
      return null;
    }
  }
}

class FocusSettings {
  const FocusSettings({
    this.profiles = const [],
    this.activeProfileId,
    this.autoWithPomodoro = false,
    this.blockBreaks = false,
  });

  final List<FocusProfile> profiles;
  final String? activeProfileId;

  /// Block automatically while the Pomodoro timer runs.
  final bool autoWithPomodoro;

  /// Also block during breaks (Windows always does, to avoid repeated prompts).
  final bool blockBreaks;

  FocusProfile? get activeProfile {
    for (final p in profiles) {
      if (p.id == activeProfileId) return p;
    }
    return null;
  }

  FocusSettings copyWith({
    List<FocusProfile>? profiles,
    String? activeProfileId,
    bool clearActive = false,
    bool? autoWithPomodoro,
    bool? blockBreaks,
  }) =>
      FocusSettings(
        profiles: profiles ?? this.profiles,
        activeProfileId:
            clearActive ? null : (activeProfileId ?? this.activeProfileId),
        autoWithPomodoro: autoWithPomodoro ?? this.autoWithPomodoro,
        blockBreaks: blockBreaks ?? this.blockBreaks,
      );

  Map<String, dynamic> toJson() => {
        'profiles': profiles.map((p) => p.toJson()).toList(),
        'active': activeProfileId,
        'auto': autoWithPomodoro,
        'breaks': blockBreaks,
      };

  factory FocusSettings.fromJson(Map<String, dynamic> j) {
    final profiles = <FocusProfile>[];
    for (final item in (j['profiles'] as List? ?? const [])) {
      final p = FocusProfile.tryFromJson(item);
      if (p != null) profiles.add(p);
    }
    return FocusSettings(
      profiles: profiles,
      activeProfileId: j['active'] as String?,
      autoWithPomodoro: j['auto'] == true,
      blockBreaks: j['breaks'] == true,
    );
  }
}
