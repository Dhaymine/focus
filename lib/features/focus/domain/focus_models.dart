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

final _siteRegex = RegExp(
    r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$');

/// Returns a bare domain ("example.com") from what the user typed
/// (a full address is accepted), or null when it is not a valid site.
String? normalizeSite(String input) {
  var s = input.trim().toLowerCase();
  if (s.isEmpty) return null;
  s = s.replaceFirst(RegExp(r'^[a-z][a-z0-9+.-]*://'), '');
  s = s.split(RegExp(r'[/?#]')).first;
  if (s.contains('@')) s = s.split('@').last;
  s = s.replaceFirst(RegExp(r':\d+$'), '');
  if (s.startsWith('www.')) s = s.substring(4);
  while (s.endsWith('.')) {
    s = s.substring(0, s.length - 1);
  }
  if (s.length > 253 || !_siteRegex.hasMatch(s)) return null;
  return s;
}

class FocusProfile {
  const FocusProfile({
    required this.id,
    required this.name,
    this.apps = const [],
    this.sites = const [],
  });

  final String id;
  final String name;
  final List<BlockedApp> apps;

  /// Bare domains (see [normalizeSite]).
  final List<String> sites;

  FocusProfile copyWith({
    String? name,
    List<BlockedApp>? apps,
    List<String>? sites,
  }) =>
      FocusProfile(
        id: id,
        name: name ?? this.name,
        apps: apps ?? this.apps,
        sites: sites ?? this.sites,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'apps': apps.map((a) => a.toJson()).toList(),
        'sites': sites,
      };

  static FocusProfile? tryFromJson(dynamic j) {
    try {
      final m = j as Map;
      final apps = <BlockedApp>[];
      for (final item in (m['apps'] as List? ?? const [])) {
        final a = BlockedApp.tryFromJson(item);
        if (a != null) apps.add(a);
      }
      final sites = <String>[
        for (final s in (m['sites'] as List? ?? const []))
          if (s is String) s,
      ];
      return FocusProfile(
        id: m['id'] as String,
        name: m['name'] as String,
        apps: apps,
        sites: sites,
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
    this.lockApps = true,
    this.strictMode = false,
    this.strictLockSettings = true,
  });

  final List<FocusProfile> profiles;
  final String? activeProfileId;

  /// Block automatically while the Pomodoro timer runs.
  final bool autoWithPomodoro;

  /// Also block during breaks (Windows always does, to avoid repeated prompts).
  final bool blockBreaks;

  /// Blocked apps cannot be opened (not only cut from the internet).
  final bool lockApps;

  /// While a study session runs: no pause/stop/restart/skip, blocking is
  /// automatic and its settings cannot be changed.
  final bool strictMode;

  /// Strict mode also locks the system Settings app (Android).
  final bool strictLockSettings;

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
    bool? lockApps,
    bool? strictMode,
    bool? strictLockSettings,
  }) =>
      FocusSettings(
        profiles: profiles ?? this.profiles,
        activeProfileId:
            clearActive ? null : (activeProfileId ?? this.activeProfileId),
        autoWithPomodoro: autoWithPomodoro ?? this.autoWithPomodoro,
        blockBreaks: blockBreaks ?? this.blockBreaks,
        lockApps: lockApps ?? this.lockApps,
        strictMode: strictMode ?? this.strictMode,
        strictLockSettings: strictLockSettings ?? this.strictLockSettings,
      );

  Map<String, dynamic> toJson() => {
        'profiles': profiles.map((p) => p.toJson()).toList(),
        'active': activeProfileId,
        'auto': autoWithPomodoro,
        'breaks': blockBreaks,
        'lock': lockApps,
        'strict': strictMode,
        'strictSettings': strictLockSettings,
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
      lockApps: j['lock'] != false,
      strictMode: j['strict'] == true,
      strictLockSettings: j['strictSettings'] != false,
    );
  }
}
