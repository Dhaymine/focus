import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../localization/regional.dart';
import '../theme/palette_presets.dart';
import 'preferences_provider.dart';

const _localeKey = 'app_locale';
const _themeKey = 'app_theme_mode';

/// null means "follow the system language".
class LocaleController extends Notifier<Locale?> {
  @override
  Locale? build() {
    final code = ref.read(sharedPreferencesProvider).getString(_localeKey);
    return localeFromCode(code);
  }

  Future<void> setLocale(Locale? locale) async {
    state = locale;
    final prefs = ref.read(sharedPreferencesProvider);
    if (locale == null) {
      await prefs.remove(_localeKey);
    } else {
      await prefs.setString(_localeKey, localeToCode(locale));
    }
  }
}

final localeProvider = NotifierProvider<LocaleController, Locale?>(
  LocaleController.new,
);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() {
    final name = ref.read(sharedPreferencesProvider).getString(_themeKey);
    return ThemeMode.values.firstWhere(
      (m) => m.name == name,
      // Only reached when nothing was saved (a new installation): follow the
      // operating system. A saved choice is always kept.
      orElse: () => ThemeMode.system,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    await ref.read(sharedPreferencesProvider).setString(_themeKey, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

const paletteKey = 'app_palette';

/// The global color palette (one of [PalettePresets.all]); independent from
/// the light / dark theme mode.
class PaletteController extends Notifier<PalettePreset> {
  @override
  PalettePreset build() => PalettePresets.byId(
    ref.read(sharedPreferencesProvider).getString(paletteKey),
  );

  Future<void> setPalette(PalettePreset preset) async {
    state = preset;
    await ref.read(sharedPreferencesProvider).setString(paletteKey, preset.id);
  }
}

final paletteProvider = NotifierProvider<PaletteController, PalettePreset>(
  PaletteController.new,
);

const _sidebarModeKey = 'sidebar_mode';
const _sidebarWidthKey = 'sidebar_width';
const _sidebarRestoreKey = 'sidebar_restore_mode';

/// What the desktop sidebar currently shows. The user never picks this from a
/// menu: it follows from dragging the sidebar edge (see
/// [SidebarState.modeForRaw]) or from the Hide / Show buttons.
enum SidebarMode { expanded, compact, hidden }

/// The sidebar's current mode plus the geometry rules shared by the shell and
/// the tests.
class SidebarState {
  const SidebarState({
    this.mode = SidebarMode.expanded,
    this.width = defaultWidth,
    this.restoreMode = SidebarMode.expanded,
  });

  final SidebarMode mode;

  /// The last expanded width. It is kept while the sidebar is compact or
  /// hidden so that it can be restored.
  final double width;

  /// What "Show" brings back after the sidebar was hidden: the mode it had
  /// just before being hidden (expanded, or icons only). Never hidden.
  final SidebarMode restoreMode;

  /// Narrowest width that still shows labels.
  static const double minWidth = 180;
  static const double maxWidth = 360;
  static const double defaultWidth = 240;

  /// Width of the icon-only sidebar.
  static const double compactWidth = 72;

  /// Dragging the edge below this width hides the sidebar.
  static const double hideThreshold = 48;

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

  /// Mode that follows from the edge being dragged to [raw] logical pixels
  /// from the start side of the window.
  static SidebarMode modeForRaw(double raw) {
    if (raw < hideThreshold) return SidebarMode.hidden;
    if (raw < minWidth) return SidebarMode.compact;
    return SidebarMode.expanded;
  }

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
        final w = clampWidth(stored);
        return w > upper ? upper : w;
    }
  }

  SidebarState copyWith({
    SidebarMode? mode,
    double? width,
    SidebarMode? restoreMode,
  }) => SidebarState(
    mode: mode ?? this.mode,
    width: width ?? this.width,
    restoreMode: restoreMode ?? this.restoreMode,
  );
}

/// Desktop sidebar mode and last expanded width, stored in the same
/// preferences as the language and theme. Mobile layouts ignore it.
///
/// The stored keys are the ones the first sidebar version used, so existing
/// preferences keep working.
class SidebarController extends Notifier<SidebarState> {
  @override
  SidebarState build() {
    final prefs = ref.read(sharedPreferencesProvider);
    final name = prefs.getString(_sidebarModeKey);
    final mode = SidebarMode.values.firstWhere(
      (m) => m.name == name,
      orElse: () => SidebarMode.expanded,
    );
    final stored = prefs.getDouble(_sidebarWidthKey);
    final restoreName = prefs.getString(_sidebarRestoreKey);
    final restore = restoreName == SidebarMode.compact.name
        ? SidebarMode.compact
        : SidebarMode.expanded;
    return SidebarState(
      mode: mode,
      width: stored == null
          ? SidebarState.defaultWidth
          : SidebarState.clampWidth(stored),
      restoreMode: mode == SidebarMode.hidden
          ? restore
          : (mode == SidebarMode.compact
                ? SidebarMode.compact
                : SidebarMode.expanded),
    );
  }

  /// Applies the result of a drag: [mode], and the new width when expanded.
  /// Compact and hidden leave the last expanded width untouched, and hiding
  /// remembers the mode the sidebar had so that [show] can bring it back.
  Future<void> commit(SidebarMode mode, {double? width}) async {
    final w = mode == SidebarMode.expanded && width != null
        ? SidebarState.clampWidth(width)
        : state.width;
    final restore = mode == SidebarMode.hidden
        ? (state.mode == SidebarMode.hidden ? state.restoreMode : state.mode)
        : mode;
    state = SidebarState(mode: mode, width: w, restoreMode: restore);
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setString(_sidebarModeKey, mode.name);
    await prefs.setDouble(_sidebarWidthKey, w);
    await prefs.setString(_sidebarRestoreKey, restore.name);
  }

  Future<void> hide() => commit(SidebarMode.hidden);

  /// Brings the sidebar back exactly as it was before it was hidden: expanded
  /// at its last expanded width (never the default width), or icons only if
  /// that is what it showed.
  Future<void> show() => commit(state.restoreMode);

  /// Back to the default expanded width.
  Future<void> resetWidth() =>
      commit(SidebarMode.expanded, width: SidebarState.defaultWidth);
}

final sidebarProvider = NotifierProvider<SidebarController, SidebarState>(
  SidebarController.new,
);
