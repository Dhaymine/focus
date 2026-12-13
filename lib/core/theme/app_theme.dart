import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'palette_presets.dart';

class AppTheme {
  AppTheme._();

  static const double radius = 20;

  /// Height of the mobile bottom navigation bar. Material 3 uses 80, which
  /// leaves too little room for content on phones; 64 keeps the 48 dp touch
  /// target of every destination.
  static const double navBarHeight = 64;

  /// The default palette (Emerald & Amber).
  static ThemeData get dark => build(Brightness.dark);

  static ThemeData get light => build(Brightness.light);

  /// Theme for a brightness and a global palette preset. The palette and the
  /// theme mode are independent: every preset has a light and a dark variant.
  static ThemeData build(
    Brightness brightness, [
    PalettePreset preset = PalettePresets.emeraldAmber,
  ]) {
    final isDark = brightness == Brightness.dark;
    final palette = buildPalette(preset, brightness);
    // The selection color is the Material primary; the action color is the
    // secondary (see the button themes below).
    // Built with the constructor (not copyWith) so every derived color,
    // notably surfaceTint, follows the palette instead of Material's default
    // purple.
    final scheme = isDark
        ? ColorScheme.dark(
            primary: palette.selected,
            onPrimary: palette.onSelected,
            secondary: palette.primary,
            onSecondary: palette.onPrimary,
            secondaryContainer: palette.selected,
            onSecondaryContainer: palette.onSelected,
            surface: AppColors.darkSurface,
            onSurface: AppColors.darkText,
            surfaceContainerHighest: AppColors.darkSurfaceHigh,
            surfaceTint: palette.selected,
          )
        : ColorScheme.light(
            primary: palette.selected,
            onPrimary: palette.onSelected,
            secondary: palette.primary,
            onSecondary: palette.onPrimary,
            secondaryContainer: palette.selected,
            onSecondaryContainer: palette.onSelected,
            surface: AppColors.lightSurface,
            onSurface: AppColors.lightText,
            surfaceContainerHighest: AppColors.lightSurfaceHigh,
            surfaceTint: palette.selected,
          );
    return _build(
      scheme: scheme,
      background: isDark ? AppColors.darkBackground : AppColors.lightBackground,
      palette: palette,
    );
  }

  static ThemeData _build({
    required ColorScheme scheme,
    required Color background,
    required AppPalette palette,
  }) {
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: scheme.onSurface,
        // The scrolled-under tint follows the selected palette.
        surfaceTintColor: palette.selected,
        iconTheme: IconThemeData(color: scheme.onSurface),
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: palette.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: palette.border),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: palette.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: DividerThemeData(color: palette.divider),
      // Amber: primary action buttons. Black text keeps 8:1 contrast on it
      // (white on amber would be only 2.3:1).
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          disabledBackgroundColor: palette.surfaceHigh,
          disabledForegroundColor: palette.textSecondary,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.primary,
        foregroundColor: palette.onPrimary,
      ),
      // Emerald for secondary buttons; the lighter emerald keeps text
      // readable on the dark surface.
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: palette.selectedText),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.selectedText,
          side: BorderSide(color: palette.border),
        ),
      ),
      // Mobile bottom bar: compact, emerald indicator on the selected item.
      navigationBarTheme: NavigationBarThemeData(
        height: navBarHeight,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: palette.selected,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? palette.onSelected
                : palette.textSecondary,
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.onSelected
              : palette.textSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.selected
              : palette.surfaceHigh,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: palette.selected,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: palette.selected,
        thumbColor: palette.selected,
        inactiveTrackColor: palette.surfaceHigh,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: palette.selected,
        selectionHandleColor: palette.selected,
      ),
      extensions: [palette],
      textTheme: ThemeData(brightness: scheme.brightness).textTheme
          .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface),
      dividerColor: palette.divider,
    );
  }
}
