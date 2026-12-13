import 'package:flutter/material.dart';

import 'app_colors.dart';

/// One of the fixed global color palettes. [primary] drives selection and
/// active states (navigation, tabs, segmented controls, progress); [secondary]
/// drives the primary action buttons and is used selectively as an accent.
@immutable
class PalettePreset {
  const PalettePreset({
    required this.id,
    required this.name,
    required this.primary,
    required this.secondary,
  });

  final String id;
  final String name;
  final Color primary;
  final Color secondary;
}

class PalettePresets {
  PalettePresets._();

  /// The palette the app always had (Emerald & Amber): the default.
  static const PalettePreset emeraldAmber = PalettePreset(
    id: 'emerald_amber',
    name: 'Emerald Amber',
    primary: AppColors.emerald,
    secondary: AppColors.amber,
  );
  static const PalettePreset caribbean = PalettePreset(
    id: 'caribbean',
    name: 'Caribbean',
    primary: Color(0xFF00A88F),
    secondary: Color(0xFFFF7657),
  );
  static const PalettePreset royalGold = PalettePreset(
    id: 'royal_gold',
    name: 'Royal Gold',
    primary: Color(0xFF39245F),
    secondary: Color(0xFFE7B83D),
  );
  static const PalettePreset oceanBreeze = PalettePreset(
    id: 'ocean_breeze',
    name: 'Ocean Breeze',
    primary: Color(0xFF176B87),
    secondary: Color(0xFF62D6C5),
  );
  static const PalettePreset rubySunset = PalettePreset(
    id: 'ruby_sunset',
    name: 'Ruby Sunset',
    primary: Color(0xFFA93658),
    secondary: Color(0xFFF5A044),
  );
  static const PalettePreset forestLime = PalettePreset(
    id: 'forest_lime',
    name: 'Forest Lime',
    primary: Color(0xFF355B45),
    secondary: Color(0xFFC5DC55),
  );

  static const PalettePreset glacier = PalettePreset(
    id: 'glacier',
    name: 'Glacier',
    primary: Color(0xFF006D77),
    secondary: Color(0xFF83C5BE),
  );
  static const PalettePreset amethyst = PalettePreset(
    id: 'amethyst',
    name: 'Amethyst',
    primary: Color(0xFF5A189A),
    secondary: Color(0xFFC77DFF),
  );
  static const PalettePreset sakura = PalettePreset(
    id: 'sakura',
    name: 'Sakura',
    primary: Color(0xFF9D174D),
    secondary: Color(0xFFF472B6),
  );
  static const PalettePreset midnight = PalettePreset(
    id: 'midnight',
    name: 'Midnight',
    primary: Color(0xFF14213D),
    secondary: Color(0xFF4361EE),
  );
  static const PalettePreset emerald = PalettePreset(
    id: 'emerald',
    name: 'Emerald',
    primary: Color(0xFF1B4332),
    secondary: Color(0xFF52B788),
  );
  static const PalettePreset volcano = PalettePreset(
    id: 'volcano',
    name: 'Volcano',
    primary: Color(0xFF9B2226),
    secondary: Color(0xFFEE6C4D),
  );
  static const PalettePreset cosmic = PalettePreset(
    id: 'cosmic',
    name: 'Cosmic',
    primary: Color(0xFF3A0CA3),
    secondary: Color(0xFF7209B7),
  );
  static const PalettePreset arctic = PalettePreset(
    id: 'arctic',
    name: 'Arctic',
    primary: Color(0xFF007F86),
    secondary: Color(0xFF48BFE3),
  );

  /// The first [initialCount] are shown by default; the rest behind "See all".
  static const int initialCount = 6;

  static const List<PalettePreset> all = [
    emeraldAmber,
    caribbean,
    royalGold,
    oceanBreeze,
    rubySunset,
    forestLime,
    glacier,
    amethyst,
    sakura,
    midnight,
    emerald,
    volcano,
    cosmic,
    arctic,
  ];

  static const PalettePreset defaultPreset = emeraldAmber;

  static PalettePreset byId(String? id) =>
      all.firstWhere((p) => p.id == id, orElse: () => defaultPreset);
}

/// WCAG contrast ratio between two opaque colors.
double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// Moves [c] toward white (dark theme) or black (light theme) until it
/// reaches [ratio] against [bg]; returns [c] unchanged when it already does.
Color ensureContrast(Color c, Color bg, double ratio, {required bool lighten}) {
  var out = c;
  for (var i = 1; i <= 20 && contrastRatio(out, bg) < ratio; i++) {
    out = Color.lerp(c, lighten ? Colors.white : Colors.black, i * 0.05)!;
  }
  return out;
}

/// Readable foreground (near-black or white) for text on [bg].
Color onColor(Color bg) =>
    contrastRatio(AppColors.black, bg) >= contrastRatio(AppColors.white, bg)
    ? AppColors.black
    : AppColors.white;

/// Builds the semantic palette of one theme for a preset. The neutral roles
/// (backgrounds, text, borders) never change; only the brand roles do.
AppPalette buildPalette(PalettePreset preset, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final base = dark ? AppPalette.dark : AppPalette.light;
  if (preset.id == PalettePresets.emeraldAmber.id) return base;
  final surface = base.surface;
  final selected = ensureContrast(preset.primary, surface, 3.0, lighten: dark);
  final selectedText = ensureContrast(
    preset.primary,
    surface,
    4.5,
    lighten: dark,
  );
  return base.copyWith(
    primary: preset.secondary,
    onPrimary: onColor(preset.secondary),
    secondary: selected,
    selected: selected,
    selectedText: selectedText,
    onSelected: onColor(selected),
    brandPrimary: preset.primary,
    brandSecondary: preset.secondary,
  );
}
