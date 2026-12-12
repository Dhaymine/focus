import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus/core/localization/generated/app_localizations.dart';
import 'package:focus/core/services/app_settings.dart';
import 'package:focus/core/services/preferences_provider.dart';
import 'package:focus/core/theme/app_colors.dart';
import 'package:focus/core/theme/app_theme.dart';
import 'package:focus/shared/widgets/theme_mode_selector.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _container(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

Future<void> _pumpSelector(
  WidgetTester tester, {
  required double width,
  required ThemeMode value,
  required ValueChanged<ThemeMode> onChanged,
  Locale locale = const Locale('en'),
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: ThemeModeSelector(value: value, onChanged: onChanged),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('theme preference', () {
    test('a new installation follows the system', () async {
      final c = await _container({});
      expect(c.read(themeModeProvider), ThemeMode.system);
    });

    test('saved choices are kept', () async {
      for (final mode in ThemeMode.values) {
        final c = await _container({'app_theme_mode': mode.name});
        expect(c.read(themeModeProvider), mode);
      }
    });

    test('a change is applied and saved', () async {
      final c = await _container({'app_theme_mode': 'dark'});
      await c.read(themeModeProvider.notifier).setThemeMode(ThemeMode.light);
      expect(c.read(themeModeProvider), ThemeMode.light);
      expect(c.read(sharedPreferencesProvider).getString('app_theme_mode'),
          'light');
    });
  });

  group('AppPalette', () {
    test('both themes carry the palette with the same brand colors', () {
      final dark = AppTheme.dark.extension<AppPalette>()!;
      final light = AppTheme.light.extension<AppPalette>()!;
      // Amber for primary actions, emerald for selected / active states.
      expect(dark.primary, AppColors.amber);
      expect(light.primary, AppColors.amber);
      expect(dark.selected, AppColors.emerald);
      expect(light.selected, AppColors.emerald);
      expect(dark.success, light.success);
      expect(dark.warning, light.warning);
      expect(dark.error, light.error);
    });

    test('neutral roles differ between light and dark', () {
      expect(AppPalette.dark.background, isNot(AppPalette.light.background));
      expect(AppPalette.dark.textPrimary, isNot(AppPalette.light.textPrimary));
      expect(AppPalette.dark.border, isNot(AppPalette.light.border));
    });

    test('lerp and copyWith keep every role', () {
      final mid = AppPalette.dark.lerp(AppPalette.light, 0.5);
      expect(mid.primary, AppColors.amber);
      expect(AppPalette.dark.copyWith(success: Colors.teal).success,
          Colors.teal);
    });
  });

  group('ThemeModeSelector', () {
    testWidgets('three options side by side on a wide layout', (tester) async {
      await _pumpSelector(tester,
          width: 720, value: ThemeMode.system, onChanged: (_) {});
      final system = tester.getCenter(find.text('System')).dy;
      expect(tester.getCenter(find.text('Light')).dy, system);
      expect(tester.getCenter(find.text('Dark')).dy, system);
      expect(tester.getCenter(find.text('Light')).dx,
          greaterThan(tester.getCenter(find.text('System')).dx));
    });

    testWidgets('stacked vertically on a narrow layout', (tester) async {
      await _pumpSelector(tester,
          width: 340, value: ThemeMode.system, onChanged: (_) {});
      final system = tester.getCenter(find.text('System')).dy;
      final light = tester.getCenter(find.text('Light')).dy;
      final dark = tester.getCenter(find.text('Dark')).dy;
      expect(light, greaterThan(system));
      expect(dark, greaterThan(light));
      expect(tester.takeException(), isNull);
    });

    testWidgets('icons and descriptions are shown', (tester) async {
      // Stacked layout: the tile gets the full width, so two lines are enough
      // even with the wide test font.
      await _pumpSelector(tester,
          width: 420, value: ThemeMode.light, onChanged: (_) {});
      expect(find.byIcon(Icons.desktop_windows_outlined), findsOneWidget);
      expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);
      expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);
      expect(find.text('Follows your device appearance'), findsOneWidget);
      expect(find.text('Always use the light theme'), findsOneWidget);
      expect(find.text('Always use the dark theme'), findsOneWidget);
    });

    testWidgets('exactly one option shows the selected state', (tester) async {
      await _pumpSelector(tester,
          width: 720, value: ThemeMode.dark, onChanged: (_) {});
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      // The check mark sits in the Dark tile, the last one.
      expect(tester.getCenter(find.byIcon(Icons.check_circle_rounded)).dx,
          greaterThan(tester.getCenter(find.text('Light')).dx));
    });

    testWidgets('tapping an option reports it', (tester) async {
      ThemeMode? picked;
      await _pumpSelector(tester,
          width: 720, value: ThemeMode.system, onChanged: (m) => picked = m);
      await tester.tap(find.text('Dark'));
      expect(picked, ThemeMode.dark);
      await tester.tap(find.text('Light'));
      expect(picked, ThemeMode.light);
    });

    for (final lang in ['fr', 'ar', 'es']) {
      testWidgets('lays out without errors in $lang (narrow and wide)',
          (tester) async {
        for (final w in [320.0, 720.0]) {
          await _pumpSelector(tester,
              width: w,
              value: ThemeMode.system,
              onChanged: (_) {},
              locale: Locale(lang));
          expect(tester.takeException(), isNull, reason: '$lang $w');
        }
      });
    }
  });
}
