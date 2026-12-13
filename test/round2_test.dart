import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus/core/localization/generated/app_localizations.dart';
import 'package:focus/core/localization/regional.dart';
import 'package:focus/core/services/app_settings.dart';
import 'package:focus/core/services/preferences_provider.dart';
import 'package:focus/core/theme/app_colors.dart';
import 'package:focus/core/theme/app_theme.dart';
import 'package:focus/core/theme/palette_presets.dart';
import 'package:focus/features/pomodoro/domain/timer_appearance.dart';
import 'package:focus/features/timetable/domain/timetable_models.dart';
import 'package:focus/features/pomodoro/presentation/timer_view.dart';
import 'package:focus/shared/widgets/app_pickers.dart';
import 'package:focus/shared/widgets/flat_progress_bar.dart';
import 'package:focus/shared/widgets/palette_selector.dart';
import 'package:focus/shared/widgets/progress_ring.dart';
import 'package:focus/shared/widgets/rect_choice_row.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(
  Widget child, {
  Locale locale = const Locale('en'),
  ThemeData? theme,
}) => MaterialApp(
  theme: theme ?? AppTheme.light,
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: [...AppLocalizations.supportedLocales, arabicMorocco],
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('palettes', () {
    test('six presets, the first is the unchanged Emerald & Amber', () {
      expect(PalettePresets.all.length, 6);
      expect(PalettePresets.all.first.primary, AppColors.emerald);
      expect(PalettePresets.all.first.secondary, AppColors.amber);
      expect(
        buildPalette(PalettePresets.emeraldAmber, Brightness.dark),
        same(AppPalette.dark),
      );
      expect(
        buildPalette(PalettePresets.emeraldAmber, Brightness.light),
        same(AppPalette.light),
      );
    });

    test('exact preset colors', () {
      final byId = {for (final p in PalettePresets.all) p.id: p};
      expect(byId['caribbean']!.primary, const Color(0xFF00A88F));
      expect(byId['caribbean']!.secondary, const Color(0xFFFF7657));
      expect(byId['royal_gold']!.primary, const Color(0xFF39245F));
      expect(byId['royal_gold']!.secondary, const Color(0xFFE7B83D));
      expect(byId['ocean_breeze']!.primary, const Color(0xFF176B87));
      expect(byId['ocean_breeze']!.secondary, const Color(0xFF62D6C5));
      expect(byId['ruby_sunset']!.primary, const Color(0xFFA93658));
      expect(byId['ruby_sunset']!.secondary, const Color(0xFFF5A044));
      expect(byId['forest_lime']!.primary, const Color(0xFF355B45));
      expect(byId['forest_lime']!.secondary, const Color(0xFFC5DC55));
    });

    test('selection color stays readable in both modes for every preset', () {
      for (final p in PalettePresets.all) {
        for (final b in Brightness.values) {
          final pal = buildPalette(p, b);
          expect(
            contrastRatio(pal.selected, pal.surface),
            greaterThan(2.9),
            reason: '${p.id} $b',
          );
          expect(
            contrastRatio(pal.onSelected, pal.selected),
            greaterThan(4.4),
            reason: '${p.id} $b',
          );
          expect(pal.brandPrimary, p.primary);
          expect(pal.brandSecondary, p.secondary);
        }
      }
    });

    test('theme mode and palette are independent', () {
      final p = PalettePresets.caribbean;
      final dark = AppTheme.build(Brightness.dark, p);
      final light = AppTheme.build(Brightness.light, p);
      expect(dark.brightness, Brightness.dark);
      expect(light.brightness, Brightness.light);
      expect(dark.extension<AppPalette>()!.brandPrimary, p.primary);
      expect(light.extension<AppPalette>()!.brandPrimary, p.primary);
    });

    test('palette choice persists', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final c1 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      expect(c1.read(paletteProvider).id, 'emerald_amber');
      await c1
          .read(paletteProvider.notifier)
          .setPalette(PalettePresets.forestLime);
      final c2 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      expect(c2.read(paletteProvider).id, 'forest_lime');
    });

    testWidgets('selector shows six previews and reports taps', (t) async {
      PalettePreset value = PalettePresets.emeraldAmber;
      await t.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (c, set) => SizedBox(
              width: 320,
              child: PaletteSelector(
                value: value,
                onChanged: (p) => set(() => value = p),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(PalettePreview), findsNWidgets(6));
      await t.tap(find.byKey(const ValueKey('palette-caribbean')));
      await t.pump();
      expect(value.id, 'caribbean');
    });
  });

  group('focus appearance', () {
    test('custom Uni color round-trips and can be cleared', () {
      const a = TimerAppearance();
      expect(a.plainColorValue, isNull);
      final b = a.copyWith(plainColorValue: 0xFF123456);
      expect(TimerAppearance.fromJson(b.toJson()).plainColorValue, 0xFF123456);
      expect(b.copyWith(clearPlainColor: true).plainColorValue, isNull);
    });

    test('Aurora gradient follows the palette; default stays identical', () {
      final aurora = TimerThemes.byId('aurora');
      expect(timerThemeColors(aurora, AppPalette.dark), aurora.colors);
      final cari = buildPalette(PalettePresets.caribbean, Brightness.light);
      expect(timerThemeColors(aurora, cari), isNot(aurora.colors));
      expect(
        timerThemeAccent(aurora, cari),
        PalettePresets.caribbean.secondary,
      );
      final mid = TimerThemes.byId('midnight');
      expect(timerThemeColors(mid, cari), mid.colors);
    });

    testWidgets('rectangular choice row selects options', (t) async {
      var v = 'a';
      await t.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (c, set) => SizedBox(
              width: 300,
              child: RectChoiceRow<String>(
                items: const [('a', 'Uni'), ('b', 'Grad'), ('c', 'Photo')],
                value: v,
                onChanged: (x) => set(() => v = x),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Grad'));
      await t.pump();
      expect(v, 'b');
    });
  });

  group('Arabic (Morocco)', () {
    test('exact month names and Western digits', () {
      final names = [
        for (var m = 1; m <= 12; m++)
          localizeDigits(
            'ar_MA',
            moroccanMonthNames(
              [
                'يناير',
                'فبراير',
                'مارس',
                'أبريل',
                'مايو',
                'يونيو',
                'يوليو',
                'أغسطس',
                'سبتمبر',
                'أكتوبر',
                'نوفمبر',
                'ديسمبر',
              ][m - 1],
            ),
          ),
      ];
      expect(names, moroccanMonths);
      expect(moroccanMonths[4], 'ماي');
      expect(moroccanMonths[11], 'دجنبر');
      expect(
        localizeDigits('ar_MA', 'السبت، ١٣ ديسمبر ٢٠٢٦'),
        'السبت، 13 دجنبر 2026',
      );
    });

    test('ordinary Arabic and other locales are untouched', () {
      const s = 'السبت، ١٣ ديسمبر ٢٠٢٦';
      expect(localizeDigits('ar', s), s);
      expect(localizeDigits('fr', 'décembre 13'), 'décembre 13');
    });

    test('Monday first only for Morocco', () {
      expect(weekStartWeekdayFor('ar', countryCode: 'MA'), DateTime.monday);
      expect(weekStartWeekdayFor('ar'), isNot(DateTime.monday));
    });

    testWidgets('date picker: Monday first, Moroccan month, Western digits', (
      t,
    ) async {
      DateTime? result;
      await t.pumpWidget(
        _host(
          Builder(
            builder: (c) => TextButton(
              onPressed: () async => result = await showAppDatePicker(
                context: c,
                initialDate: DateTime(2026, 12, 13),
                firstDate: DateTime(2020),
                lastDate: DateTime(2030),
              ),
              child: const Text('open'),
            ),
          ),
          locale: arabicMorocco,
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('دجنبر 2026'), findsOneWidget);
      // 1 December 2026 is a Tuesday: second column in a Monday-first grid.
      expect(find.byKey(const ValueKey('picker-day-1')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('picker-day-20')));
      await t.tap(find.byKey(const ValueKey('picker-ok')));
      await t.pumpAndSettle();
      expect(result, DateTime(2026, 12, 20));
    });

    testWidgets('time picker returns the chosen 24h time', (t) async {
      TimeOfDay? result;
      await t.pumpWidget(
        _host(
          Builder(
            builder: (c) => TextButton(
              onPressed: () async => result = await showAppTimePicker(
                context: c,
                initialTime: const TimeOfDay(hour: 9, minute: 59),
              ),
              child: const Text('open'),
            ),
          ),
          locale: arabicMorocco,
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.text('09'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('time-minute-up')));
      await t.tap(find.byKey(const ValueKey('picker-ok')));
      await t.pumpAndSettle();
      expect(result, const TimeOfDay(hour: 9, minute: 0));
    });
  });

  group('progress rendering', () {
    testWidgets('flat bar has no stop dot and fills proportionally', (t) async {
      await t.pumpWidget(
        _host(const SizedBox(width: 200, child: FlatProgressBar(value: 0.5))),
      );
      final fill = t.getSize(find.byType(FractionallySizedBox));
      expect(fill.width, closeTo(100, 0.5));
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('ring start cap is fully opaque (no faded half dot)', (
      t,
    ) async {
      final key = GlobalKey();
      await t.pumpWidget(
        MaterialApp(
          home: Center(
            child: RepaintBoundary(
              key: key,
              child: const ProgressRing(
                value: 0.5,
                size: 100,
                strokeWidth: 12,
                colors: [Color(0xFFFF0000), Color(0xFFFFB0B0)],
                trackColor: Color(0x00000000),
              ),
            ),
          ),
        ),
      );
      final bytes = await t.runAsync(() async {
        final b =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage();
        return img.toByteData(format: ui.ImageByteFormat.rawRgba);
      });
      // Just left of 12 o'clock on the stroke centre line (the cap half).
      const x = 47, y = 6;
      final o = (y * 100 + x) * 4;
      expect(bytes!.getUint8(o + 3), 255, reason: 'cap must be opaque');
      expect(bytes.getUint8(o), 255);
      expect(bytes.getUint8(o + 1), lessThan(10));
    });
  });

  group('round 3', () {
    testWidgets('palette previews actually paint their colors', (t) async {
      await t.pumpWidget(
        _host(
          const SizedBox(
            width: 300,
            child: PalettePreview(
              preset: PalettePresets.caribbean,
              selected: false,
              onTap: _noop,
            ),
          ),
        ),
      );
      final boxes = t.widgetList<ColoredBox>(
        find.descendant(
          of: find.byType(PalettePreview),
          matching: find.byType(ColoredBox),
        ),
      );
      expect(boxes.map((b) => b.color), contains(const Color(0xFF00A88F)));
      for (final b
          in find
              .descendant(
                of: find.byType(PalettePreview),
                matching: find.byType(ColoredBox),
              )
              .evaluate()) {
        final size = (b.renderObject! as RenderBox).size;
        if (size.width > 0) expect(size.height, greaterThan(10));
      }
    });

    test('theme scheme follows the palette, no default purple tint', () {
      for (final p in PalettePresets.all) {
        for (final b in Brightness.values) {
          final th = AppTheme.build(b, p);
          final pal = th.extension<AppPalette>()!;
          expect(th.colorScheme.primary, pal.selected);
          expect(th.colorScheme.surfaceTint, pal.selected);
          expect(th.appBarTheme.surfaceTintColor, pal.selected);
        }
      }
    });

    test('every palette gradient is a Focus theme; Auto is separate', () {
      final ids = TimerThemes.all.map((t) => t.id).toSet();
      for (final p in PalettePresets.all) {
        expect(ids, contains('palette_${p.id}'));
      }
      for (final id in ['aurora', 'midnight', 'sunset', 'forest', 'mono']) {
        expect(ids, contains(id));
      }
      expect(ids, isNot(contains(TimerThemes.autoId)));
      expect(ids.length, TimerThemes.all.length);
      expect(
        TimerThemes.byId('palette_emerald_amber').colors,
        TimerThemes.byId('aurora').colors,
      );
    });

    testWidgets('Auto theme cycles by itself', (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: AutoThemeCycle(
            interval: const Duration(seconds: 1),
            builder: (id) => Text(id, key: ValueKey(id)),
          ),
        ),
      );
      expect(find.text(TimerThemes.all.first.id), findsOneWidget);
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      expect(find.text(TimerThemes.all[1].id), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  });
}

void _noop() {}
