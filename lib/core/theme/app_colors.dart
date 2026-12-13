import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand identity: Emerald & Amber on White & Black.
  /// Selected items, active tabs, filters, focus and other active states.
  static const Color emerald = Color(0xFF16866A);

  /// A lighter emerald used for emerald TEXT on the dark theme, where
  /// [emerald] itself is just under the 4.5:1 text contrast on dark surfaces
  /// (the brand emerald still draws fills and indicators in both themes).
  static const Color emeraldOnDark = Color(0xFF3DB896);

  /// Primary action buttons and the main interactive highlights.
  static const Color amber = Color(0xFFE69A45);
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF111111);

  /// Functional color of the "low" task priority. It is not part of the brand
  /// identity: priorities keep their own meaning (low / medium / high).
  static const Color priorityLow = Color(0xFF3D8BFF);

  // Dark palette (black based)
  static const Color darkBackground = Color(0xFF111111);
  static const Color darkSurface = Color(0xFF1B1B1B);
  static const Color darkSurfaceHigh = Color(0xFF282828);
  static const Color darkText = Color(0xFFF5F5F5);
  static const Color darkTextMuted = Color(0xFFA3A3A3);

  // Light palette (white based)
  static const Color lightBackground = Color(0xFFF5F5F4);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceHigh = Color(0xFFEAEAE8);
  static const Color lightText = Color(0xFF111111);
  static const Color lightTextMuted = Color(0xFF666666);

  // Status colors (the values the app already used for priorities and tasks).
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);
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
    required this.selectedText,
    required this.onSelected,
    required this.brandPrimary,
    required this.brandSecondary,
    required this.onPrimary,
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

  /// Brand color for primary actions (amber).
  final Color primary;

  /// Text and icons on top of [primary].
  final Color onPrimary;

  /// Accent for secondary actions.
  final Color secondary;

  /// Accent of selected items (navigation, chips, tabs, option tiles): emerald.
  final Color selected;

  /// Emerald used for text or thin icons on the surface (readable in both
  /// themes; [selected] is for fills and indicators).
  final Color selectedText;

  /// Text and icons on top of [selected] fills.
  final Color onSelected;

  /// The raw colors of the chosen global palette (first = selection color,
  /// second = action color), for gradients and the Pomodoro timer.
  final Color brandPrimary;
  final Color brandSecondary;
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
    border: Color(0x1FF5F5F5),
    divider: Color(0x14F5F5F5),
    primary: AppColors.amber,
    onPrimary: AppColors.black,
    secondary: AppColors.emerald,
    selected: AppColors.emerald,
    selectedText: AppColors.emeraldOnDark,
    onSelected: AppColors.white,
    brandPrimary: AppColors.emerald,
    brandSecondary: AppColors.amber,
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
    border: Color(0x1F111111),
    divider: Color(0x14111111),
    primary: AppColors.amber,
    onPrimary: AppColors.black,
    secondary: AppColors.emerald,
    selected: AppColors.emerald,
    selectedText: AppColors.emerald,
    onSelected: AppColors.white,
    brandPrimary: AppColors.emerald,
    brandSecondary: AppColors.amber,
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
    Color? onPrimary,
    Color? secondary,
    Color? selected,
    Color? selectedText,
    Color? onSelected,
    Color? brandPrimary,
    Color? brandSecondary,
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
      onPrimary: onPrimary ?? this.onPrimary,
      secondary: secondary ?? this.secondary,
      selected: selected ?? this.selected,
      selectedText: selectedText ?? this.selectedText,
      onSelected: onSelected ?? this.onSelected,
      brandPrimary: brandPrimary ?? this.brandPrimary,
      brandSecondary: brandSecondary ?? this.brandSecondary,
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
      onPrimary: mix(onPrimary, other.onPrimary),
      secondary: mix(secondary, other.secondary),
      selected: mix(selected, other.selected),
      selectedText: mix(selectedText, other.selectedText),
      onSelected: mix(onSelected, other.onSelected),
      brandPrimary: mix(brandPrimary, other.brandPrimary),
      brandSecondary: mix(brandSecondary, other.brandSecondary),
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
