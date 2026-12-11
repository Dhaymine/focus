import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Accents
  static const Color purple = Color(0xFF7C5CFF);
  static const Color blue = Color(0xFF3D8BFF);

  // Dark palette (deep charcoal)
  static const Color darkBackground = Color(0xFF121214);
  static const Color darkSurface = Color(0xFF1C1C21);
  static const Color darkSurfaceHigh = Color(0xFF26262D);
  static const Color darkText = Color(0xFFF2F2F7);
  static const Color darkTextMuted = Color(0xFF9A9AA8);

  // Light palette
  static const Color lightBackground = Color(0xFFF6F6FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceHigh = Color(0xFFECECF3);
  static const Color lightText = Color(0xFF16161A);
  static const Color lightTextMuted = Color(0xFF6B6B7B);

  // Status colors (the values the app already used for priorities and tasks).
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [purple, blue],
  );
}

/// Semantic color roles, one value per theme. Screens read these instead of
/// hardcoding colors; the same brand colors are used in light and dark, only
/// the neutral roles change.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceHigh,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
    required this.divider,
    required this.primary,
    required this.secondary,
    required this.selected,
    required this.success,
    required this.warning,
    required this.error,
  });

  final Color background;
  final Color surface;
  final Color surfaceHigh;
  final Color textPrimary;
  final Color textSecondary;

  /// Subtle outline of cards and controls.
  final Color border;
  final Color divider;

  /// Brand color for primary actions.
  final Color primary;

  /// Accent for secondary actions.
  final Color secondary;

  /// Accent of selected items (navigation, chips, option tiles).
  final Color selected;
  final Color success;
  final Color warning;
  final Color error;

  static const AppPalette dark = AppPalette(
    background: AppColors.darkBackground,
    surface: AppColors.darkSurface,
    surfaceHigh: AppColors.darkSurfaceHigh,
    textPrimary: AppColors.darkText,
    textSecondary: AppColors.darkTextMuted,
    // The primary text color at roughly 12% / 8% opacity.
    border: Color(0x1FF2F2F7),
    divider: Color(0x14F2F2F7),
    primary: AppColors.purple,
    secondary: AppColors.blue,
    selected: AppColors.blue,
    success: AppColors.success,
    warning: AppColors.warning,
    error: AppColors.danger,
  );

  static const AppPalette light = AppPalette(
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    surfaceHigh: AppColors.lightSurfaceHigh,
    textPrimary: AppColors.lightText,
    textSecondary: AppColors.lightTextMuted,
    border: Color(0x1F16161A),
    divider: Color(0x1416161A),
    primary: AppColors.purple,
    secondary: AppColors.blue,
    selected: AppColors.blue,
    success: AppColors.success,
    warning: AppColors.warning,
    error: AppColors.danger,
  );

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceHigh,
    Color? textPrimary,
    Color? textSecondary,
    Color? border,
    Color? divider,
    Color? primary,
    Color? secondary,
    Color? selected,
    Color? success,
    Color? warning,
    Color? error,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceHigh: surfaceHigh ?? this.surfaceHigh,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      border: border ?? this.border,
      divider: divider ?? this.divider,
      primary: primary ?? this.primary,
      secondary: secondary ?? this.secondary,
      selected: selected ?? this.selected,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceHigh: mix(surfaceHigh, other.surfaceHigh),
      textPrimary: mix(textPrimary, other.textPrimary),
      textSecondary: mix(textSecondary, other.textSecondary),
      border: mix(border, other.border),
      divider: mix(divider, other.divider),
      primary: mix(primary, other.primary),
      secondary: mix(secondary, other.secondary),
      selected: mix(selected, other.selected),
      success: mix(success, other.success),
      warning: mix(warning, other.warning),
      error: mix(error, other.error),
    );
  }
}

extension AppPaletteContext on BuildContext {
  /// The semantic colors of the current theme.
  AppPalette get palette {
    final theme = Theme.of(this);
    return theme.extension<AppPalette>() ??
        (theme.brightness == Brightness.dark
            ? AppPalette.dark
            : AppPalette.light);
  }
}
