import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppTheme {
  AppTheme._();

  static const double radius = 20;

  /// Height of the mobile bottom navigation bar. Material 3 uses 80, which
  /// leaves too little room for content on phones; 64 keeps the 48 dp touch
  /// target of every destination.
  static const double navBarHeight = 64;

  static ThemeData get dark {
    final scheme = ColorScheme.dark(
      // Emerald is the active / selected color; amber is reserved for the
      // primary action buttons (see the button themes below).
      primary: AppColors.emerald,
      onPrimary: AppColors.white,
      secondary: AppColors.amber,
      onSecondary: AppColors.black,
      secondaryContainer: AppColors.emerald,
      onSecondaryContainer: AppColors.white,
      surface: AppColors.darkSurface,
      onSurface: AppColors.darkText,
      surfaceContainerHighest: AppColors.darkSurfaceHigh,
    );
    return _build(
      scheme: scheme,
      background: AppColors.darkBackground,
      palette: AppPalette.dark,
    );
  }

  static ThemeData get light {
    final scheme = ColorScheme.light(
      primary: AppColors.emerald,
      onPrimary: AppColors.white,
      secondary: AppColors.amber,
      onSecondary: AppColors.black,
      secondaryContainer: AppColors.emerald,
      onSecondaryContainer: AppColors.white,
      surface: AppColors.lightSurface,
      onSurface: AppColors.lightText,
      surfaceContainerHighest: AppColors.lightSurfaceHigh,
    );
    return _build(
      scheme: scheme,
      background: AppColors.lightBackground,
      palette: AppPalette.light,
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
                ? AppColors.white
                : palette.textSecondary,
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.white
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
