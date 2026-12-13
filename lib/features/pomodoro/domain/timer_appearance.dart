import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/palette_presets.dart';

enum TimerStyle { circular, digital, minimal }

/// [auto] follows the global palette; [plain] is one solid color; [gradient]
/// is a chosen gradient (its own Auto choice follows the palette too).
enum TimerBackground { auto, plain, gradient, photo }

class TimerTheme {
  const TimerTheme(this.id, this.colors, this.accent);

  final String id;
  final List<Color> colors;
  final Color accent;
}

/// Gradient of a palette: dark enough for white text on top.
List<Color> paletteGradient(Color primary, Color secondary) {
  Color dark(Color c) => ensureContrast(c, Colors.white, 4.5, lighten: false);
  return [dark(primary), dark(Color.lerp(primary, secondary, 0.55)!)];
}

/// Gradient colors of a Focus theme. Auto follows the selected global palette
/// (statically: it never rotates); the other themes keep their own fixed
/// colors. The default Emerald & Amber palette gives the original colors.
List<Color> timerThemeColors(TimerTheme t, AppPalette palette) {
  if (t.id != TimerThemes.autoId) return t.colors;
  final p = palette.brandPrimary;
  final s = palette.brandSecondary;
  if (p == AppColors.emerald && s == AppColors.amber) return t.colors;
  return paletteGradient(p, s);
}

/// Automatic accent (ring, progress) of a Focus theme.
Color timerThemeAccent(TimerTheme t, AppPalette palette) =>
    t.id == TimerThemes.autoId ? palette.brandSecondary : t.accent;

class TimerThemes {
  TimerThemes._();

  static const _base = [
    TimerTheme(autoId, [
      Color(0xFF16866A),
      Color(0xFF0E5C48),
    ], Color(0xFFE69A45)),
    TimerTheme('midnight', [
      Color(0xFF141A38),
      Color(0xFF3A4BA0),
    ], Color(0xFF8AA4FF)),
    TimerTheme('sunset', [
      Color(0xFFFF7E5F),
      Color(0xFFB4457A),
    ], Color(0xFFFFFFFF)),
    TimerTheme('forest', [
      Color(0xFF0B6E4F),
      Color(0xFF1FA67A),
    ], Color(0xFFD9FFE9)),
    TimerTheme('mono', [
      Color(0xFF1E1E22),
      Color(0xFF4A4A55),
    ], Color(0xFFF2F2F7)),
  ];

  /// Id of the Auto gradient: the two colors of the selected palette.
  static const autoId = 'auto';

  /// One fixed theme per global palette, so every palette gradient stays
  /// available whichever palette is active. Emerald & Amber keeps its
  /// original colors.
  /// The palettes that already had a gradient theme (the original six).
  static final List<PalettePreset> _themePresets = PalettePresets.all
      .take(6)
      .toList();

  static final List<TimerTheme> palettes = [
    for (final p in _themePresets)
      TimerTheme(
        'palette_${p.id}',
        p.id == PalettePresets.emeraldAmber.id
            ? const [Color(0xFF16866A), Color(0xFF0E5C48)]
            : paletteGradient(p.primary, p.secondary),
        p.secondary,
      ),
  ];

  /// Every selectable gradient, Auto first.
  static final List<TimerTheme> all = [..._base, ...palettes];

  /// Display name of a palette theme, or null for the built-in ones.
  static String? paletteName(String id) {
    for (final p in _themePresets) {
      if (id == 'palette_${p.id}') return p.name;
    }
    return null;
  }

  /// Saved ids from older versions: the former default "aurora" (and the
  /// former cycling "auto") are now the static palette-following Auto.
  static String migrateId(String? id) =>
      id == null || id == 'aurora' ? autoId : id;

  static TimerTheme byId(String id) =>
      all.firstWhere((t) => t.id == id, orElse: () => all.first);
}

const accentChoices = <Color>[
  Color(0xFF7C5CFF),
  Color(0xFF3D8BFF),
  Color(0xFF22C55E),
  Color(0xFFF59E0B),
  Color(0xFFEF4444),
  Color(0xFFEC4899),
  Color(0xFF14B8A6),
  Color(0xFFFFFFFF),
];

class TimerFonts {
  TimerFonts._();

  static const ids = ['default', 'mono', 'serif'];

  static String? family(String id) => switch (id) {
    'mono' => 'monospace',
    'serif' => 'serif',
    _ => null,
  };

  static List<String> fallback(String id) => switch (id) {
    'mono' => const ['Consolas', 'Menlo', 'Courier New'],
    'serif' => const ['Georgia', 'Times New Roman'],
    _ => const [],
  };
}

class TimerAppearance {
  const TimerAppearance({
    this.style = TimerStyle.circular,
    this.themeId = TimerThemes.autoId,
    this.accentValue,
    this.fontId = 'default',
    this.fontScale = 1.0,
    this.showRing = true,
    this.background = TimerBackground.auto,
    this.photoPath,
    this.plainColorValue,
  });

  final TimerStyle style;
  final String themeId;
  final int? accentValue;
  final String fontId;
  final double fontScale;
  final bool showRing;
  final TimerBackground background;
  final String? photoPath;

  /// Custom solid (Uni) background color; null = automatic (theme surface).
  final int? plainColorValue;

  TimerAppearance copyWith({
    TimerStyle? style,
    String? themeId,
    int? accentValue,
    bool clearAccent = false,
    String? fontId,
    double? fontScale,
    bool? showRing,
    TimerBackground? background,
    String? photoPath,
    bool clearPhoto = false,
    int? plainColorValue,
    bool clearPlainColor = false,
  }) {
    return TimerAppearance(
      style: style ?? this.style,
      themeId: themeId ?? this.themeId,
      accentValue: clearAccent ? null : (accentValue ?? this.accentValue),
      fontId: fontId ?? this.fontId,
      fontScale: fontScale ?? this.fontScale,
      showRing: showRing ?? this.showRing,
      background: background ?? this.background,
      photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
      plainColorValue: clearPlainColor
          ? null
          : (plainColorValue ?? this.plainColorValue),
    );
  }

  Map<String, dynamic> toJson() => {
    'style': style.name,
    'themeId': themeId,
    'accent': accentValue,
    'fontId': fontId,
    'fontScale': fontScale,
    'showRing': showRing,
    'background': background.name,
    'photo': photoPath,
    'plainColor': plainColorValue,
  };

  factory TimerAppearance.fromJson(Map<String, dynamic> j) {
    return TimerAppearance(
      style: TimerStyle.values.firstWhere(
        (e) => e.name == j['style'],
        orElse: () => TimerStyle.circular,
      ),
      themeId: TimerThemes.migrateId(j['themeId'] as String?),
      accentValue: (j['accent'] as num?)?.toInt(),
      fontId: (j['fontId'] as String?) ?? 'default',
      fontScale: ((j['fontScale'] as num?)?.toDouble() ?? 1.0).clamp(0.7, 1.5),
      showRing: j['showRing'] != false,
      background: TimerBackground.values.firstWhere(
        (e) => e.name == j['background'],
        orElse: () => TimerBackground.auto,
      ),
      photoPath: j['photo'] as String?,
      plainColorValue: (j['plainColor'] as num?)?.toInt(),
    );
  }
}
