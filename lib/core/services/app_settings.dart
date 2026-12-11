import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'preferences_provider.dart';

const _localeKey = 'app_locale';
const _themeKey = 'app_theme_mode';

/// null means "follow the system language".
class LocaleController extends Notifier<Locale?> {
  @override
  Locale? build() {
    final code = ref.read(sharedPreferencesProvider).getString(_localeKey);
    if (code == null || code.isEmpty) return null;
    return Locale(code);
  }

  Future<void> setLocale(Locale? locale) async {
    state = locale;
    final prefs = ref.read(sharedPreferencesProvider);
    if (locale == null) {
      await prefs.remove(_localeKey);
    } else {
      await prefs.setString(_localeKey, locale.languageCode);
    }
  }
}

final localeProvider =
    NotifierProvider<LocaleController, Locale?>(LocaleController.new);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final name = ref.read(sharedPreferencesProvider).getString(_themeKey);
    return ThemeMode.values.firstWhere(
      (m) => m.name == name,
      orElse: () => ThemeMode.dark,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    await ref.read(sharedPreferencesProvider).setString(_themeKey, mode.name);
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);

const _sidebarModeKey = 'sidebar_mode';
const _sidebarWidthKey = 'sidebar_width';

/// How the desktop navigation sidebar is shown.
enum SidebarMode { expanded, compact, hidden }

/// The user's sidebar choice plus the geometry rules shared by the shell and
/// the tests.
class SidebarState {
  const SidebarState({
    this.mode = SidebarMode.expanded,
    this.width = defaultWidth,
  });

  final SidebarMode mode;

  /// Width used by [SidebarMode.expanded].
  final double width;

  static const double minWidth = 200;
  static const double maxWidth = 360;
  static const double defaultWidth = 240;

  /// Width of the icon-only sidebar.
  static const double compactWidth = 72;

  /// The content area never gets narrower than this because of the sidebar.
  static const double minContentWidth = 400;

  static double clampWidth(double value) =>
      value.clamp(minWidth, maxWidth).toDouble();

  /// Largest expanded width that still leaves [minContentWidth] for the
  /// content, or less than [minWidth] when the window is too small for an
  /// expanded sidebar.
  static double maxWidthFor(double available) =>
      available - minContentWidth < maxWidth
          ? available - minContentWidth
          : maxWidth;

  /// The width the sidebar really gets inside a window of [available] pixels.
  /// The saved preference is never changed by this: a small window simply
  /// falls back to the icon-only sidebar until it is large enough again.
  static double effectiveWidth(
    SidebarMode mode,
    double stored,
    double available,
  ) {
    switch (mode) {
      case SidebarMode.hidden:
        return 0;
      case SidebarMode.compact:
        return compactWidth;
      case SidebarMode.expanded:
        final upper = maxWidthFor(available);
        if (upper < minWidth) return compactWidth;
        return clampWidth(stored) > upper ? upper : clampWidth(stored);
    }
  }

  SidebarState copyWith({SidebarMode? mode, double? width}) =>
      SidebarState(mode: mode ?? this.mode, width: width ?? this.width);
}

/// Desktop sidebar mode and width, stored in the same preferences as the
/// language and theme. Mobile layouts ignore it.
class SidebarController extends Notifier<SidebarState> {
  SidebarMode _lastVisible = SidebarMode.expanded;

  @override
  SidebarState build() {
    final prefs = ref.read(sharedPreferencesProvider);
    final name = prefs.getString(_sidebarModeKey);
    final mode = SidebarMode.values.firstWhere(
      (m) => m.name == name,
      orElse: () => SidebarMode.expanded,
    );
    final stored = prefs.getDouble(_sidebarWidthKey);
    if (mode != SidebarMode.hidden) _lastVisible = mode;
    return SidebarState(
      mode: mode,
      width: stored == null
          ? SidebarState.defaultWidth
          : SidebarState.clampWidth(stored),
    );
  }

  Future<void> setMode(SidebarMode mode) async {
    if (mode != SidebarMode.hidden) _lastVisible = mode;
    state = state.copyWith(mode: mode);
    await ref.read(sharedPreferencesProvider).setString(_sidebarModeKey, mode.name);
  }

  /// Brings the sidebar back in the mode it had before it was hidden.
  Future<void> show() => setMode(_lastVisible);

  Future<void> setWidth(double width) async {
    final clamped = SidebarState.clampWidth(width);
    state = state.copyWith(width: clamped);
    await ref.read(sharedPreferencesProvider).setDouble(_sidebarWidthKey, clamped);
  }
}

final sidebarProvider =
    NotifierProvider<SidebarController, SidebarState>(SidebarController.new);
