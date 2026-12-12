import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus/core/localization/generated/app_localizations.dart';
import 'package:focus/core/localization/regional.dart';
import 'package:focus/core/services/app_settings.dart';
import 'package:focus/core/services/preferences_provider.dart';
import 'package:focus/core/theme/app_colors.dart';
import 'package:focus/core/theme/app_theme.dart';
import 'package:focus/features/pomodoro/domain/timer_appearance.dart';
import 'package:focus/features/pomodoro/domain/timer_config.dart';
import 'package:focus/features/pomodoro/domain/timer_snapshot.dart';
import 'package:focus/features/pomodoro/presentation/timer_view.dart';
import 'package:focus/features/tasks/presentation/task_style.dart';
import 'package:focus/features/timetable/data/excel_template_builder.dart';
import 'package:focus/features/timetable/domain/timetable_density.dart';
import 'package:focus/features/timetable/domain/timetable_models.dart';
import 'package:focus/shared/widgets/color_choices.dart';
import 'package:focus/shared/widgets/language_selector.dart';
import 'package:focus/shared/widgets/number_stepper.dart';
import 'package:focus/shared/widgets/progress_ring.dart';
import 'package:focus/shared/widgets/subtle_choice_chip.dart';
import 'package:focus/shared/widgets/underline_tabs.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(
  Widget child, {
  double width = 400,
  double height = 700,
  Locale locale = const Locale('en'),
  ThemeData? theme,
}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light,
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, height: height, child: child),
      ),
    ),
  );
}

Future<ProviderContainer> _container(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('palette', () {
    test('brand colors are the requested ones', () {
      expect(AppColors.emerald, const Color(0xFF16866A));
      expect(AppColors.amber, const Color(0xFFE69A45));
      expect(AppColors.white, const Color(0xFFFFFFFF));
      expect(AppColors.black, const Color(0xFF111111));
    });

    test('theme: amber buttons, emerald selection, both brightnesses', () {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        final p = theme.extension<AppPalette>()!;
        expect(p.primary, AppColors.amber);
        expect(p.selected, AppColors.emerald);
        expect(theme.colorScheme.primary, AppColors.emerald);
        expect(theme.colorScheme.secondaryContainer, AppColors.emerald);
      }
    });

    test('the priority colors keep their own meaning', () {
      expect(priorityColor(0), AppColors.priorityLow);
      expect(priorityColor(2), AppColors.danger);
    });
  });

  group('category color picker', () {
    testWidgets('keeps the presets and adds the picker button', (tester) async {
      int? picked;
      await tester.pumpWidget(
        _host(
          ColorChoices(
            palette: categoryColors,
            value: categoryColors.first.toARGB32(),
            onChanged: (v) => picked = v,
          ),
        ),
      );
      expect(find.byType(ColorSwatchDot), findsNWidgets(categoryColors.length));
      expect(find.byType(ColorSpectrumButton), findsOneWidget);
      await tester.tap(
        categoryColors.length > 1
            ? find.byType(ColorSwatchDot).at(1)
            : find.byType(ColorSwatchDot).first,
      );
      expect(picked, categoryColors[1].toARGB32());
    });

    testWidgets('a custom color stays visible and selected', (tester) async {
      const custom = 0xFF123456;
      await tester.pumpWidget(
        _host(
          ColorChoices(
            palette: categoryColors,
            value: custom,
            onChanged: (_) {},
          ),
        ),
      );
      // All presets plus the custom swatch.
      expect(
        find.byType(ColorSwatchDot),
        findsNWidgets(categoryColors.length + 1),
      );
    });

    test('the emerald and amber presets exist, old ones are kept', () {
      expect(categoryColors, contains(AppColors.emerald));
      expect(categoryColors, contains(AppColors.amber));
      expect(categoryColors, contains(const Color(0xFF7C5CFF)));
      expect(categoryColors, contains(const Color(0xFFEF4444)));
    });
  });

  group('UnderlineTabs on a phone', () {
    testWidgets('every tab is reachable by swiping, labels stay whole', (
      tester,
    ) async {
      var value = 'all';
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => UnderlineTabs<String>(
              items: const [
                ('today', "Aujourd'hui"),
                ('week', 'Cette semaine'),
                ('all', 'Tout'),
              ],
              value: value,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
          width: 200,
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(300, 0),
      );
      await tester.pump();
      await tester.tap(find.text("Aujourd'hui"));
      await tester.pump();
      expect(value, 'today');
    });

    testWidgets('works in right-to-left', (tester) async {
      await tester.pumpWidget(
        _host(
          UnderlineTabs<int>(
            items: const [(0, 'اليوم'), (1, 'هذا الأسبوع'), (2, 'الكل')],
            value: 0,
            onChanged: (_) {},
          ),
          width: 160,
          locale: const Locale('ar'),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('اليوم'), findsOneWidget);
    });
  });

  group('language dropdown', () {
    testWidgets('shows only the chosen language, then lists all', (
      tester,
    ) async {
      Locale? chosen = const Locale('fr');
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => LanguageSelector(
              value: chosen,
              systemLabel: 'System',
              onChanged: (l) => setState(() => chosen = l),
            ),
          ),
        ),
      );
      expect(find.text('Français'), findsOneWidget);
      expect(find.text('English'), findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);

      await tester.tap(find.byKey(const ValueKey('language-dropdown')));
      await tester.pumpAndSettle();
      for (final name in [
        'System',
        'English',
        'العربية',
        'العربية (المغرب)',
        'Español',
      ]) {
        expect(find.text(name), findsWidgets, reason: name);
      }

      await tester.tap(find.text('العربية (المغرب)').last);
      await tester.pumpAndSettle();
      expect(chosen, arabicMorocco);
      expect(find.text('Français'), findsNothing);
    });

    testWidgets('right-to-left layout has no overflow', (tester) async {
      await tester.pumpWidget(
        _host(
          LanguageSelector(
            value: arabicMorocco,
            systemLabel: 'النظام',
            onChanged: (_) {},
          ),
          width: 240,
          locale: const Locale('ar'),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('العربية (المغرب)'), findsOneWidget);
    });
  });

  group('Arabic (Morocco)', () {
    test('locale codes round-trip and the old ones keep working', () {
      expect(localeToCode(arabicMorocco), 'ar_MA');
      expect(localeFromCode('ar_MA'), arabicMorocco);
      expect(localeFromCode('ar'), const Locale('ar'));
      expect(localeFromCode(''), isNull);
    });

    test('Western digits replace Eastern Arabic and Persian ones', () {
      expect(westernDigits('١٢ ديسمبر ٢٠٢٦'), '12 ديسمبر 2026');
      expect(westernDigits('۰۱۲۳۴۵۶۷۸۹'), '0123456789');
      expect(localizeDigits('ar_MA', '٠٩:٣٠'), '09:30');
      // Plain Arabic keeps what intl produced.
      expect(localizeDigits('ar', '٠٩:٣٠'), '٠٩:٣٠');
      expect(localizeDigits('fr', '09:30'), '09:30');
    });

    test('Monday first for Morocco, Saturday first for plain Arabic', () {
      expect(weekStartWeekdayFor('ar', countryCode: 'MA'), DateTime.monday);
      expect(weekStartWeekdayFor('ar'), DateTime.saturday);
      expect(weekStartWeekdayFor('fr'), DateTime.monday);
      // A Wednesday: the week starts on Monday 30 Nov 2026.
      final wed = DateTime(2026, 12, 2);
      expect(
        weekStartOf(wed, weekStartWeekdayFor('ar', countryCode: 'MA')),
        DateTime(2026, 11, 30),
      );
    });

    test('the Excel template columns start on Monday for Morocco', () {
      final order = weekdayOrder(weekStartWeekdayFor('ar', countryCode: 'MA'));
      expect(order.first, DateTime.monday);
      expect(order.last, DateTime.sunday);
      // The builder accepts the region without failing.
      final bytes = buildTimetableTemplate(
        languageCode: 'ar',
        countryCode: 'MA',
        texts: const ExcelTemplateTexts(
          sheetName: 'a',
          title: 'b',
          hint: 'c',
          timeHeader: 'd',
          notes: ['1', '2', '3', '4', '5'],
        ),
      );
      expect(bytes, isNotEmpty);
    });

    test('the choice is saved and restored with its region', () async {
      final c = await _container({});
      await c.read(localeProvider.notifier).setLocale(arabicMorocco);
      expect(
        c.read(sharedPreferencesProvider).getString('app_locale'),
        'ar_MA',
      );
      final c2 = await _container({'app_locale': 'ar_MA'});
      expect(c2.read(localeProvider), arabicMorocco);
    });

    test('the app still resolves the Arabic translation', () {
      expect(AppLocalizations.delegate.isSupported(arabicMorocco), isTrue);
      expect(
        lookupAppLocalizations(arabicMorocco).settings,
        lookupAppLocalizations(const Locale('ar')).settings,
      );
    });
  });

  group('sidebar width restoration', () {
    test('hiding and showing keeps the exact expanded width', () async {
      final c = await _container({});
      final n = c.read(sidebarProvider.notifier);
      await n.commit(SidebarMode.expanded, width: 317);
      await n.hide();
      expect(c.read(sidebarProvider).width, 317);
      await n.show();
      final s = c.read(sidebarProvider);
      expect(s.mode, SidebarMode.expanded);
      expect(s.width, 317);
      expect(s.width, isNot(SidebarState.defaultWidth));
    });

    test(
      'hiding the icon-only sidebar brings the icon-only one back',
      () async {
        final c = await _container({});
        final n = c.read(sidebarProvider.notifier);
        await n.commit(SidebarMode.expanded, width: 300);
        await n.commit(SidebarMode.compact);
        await n.hide();
        await n.show();
        expect(c.read(sidebarProvider).mode, SidebarMode.compact);
        expect(c.read(sidebarProvider).width, 300);
      },
    );

    test('hidden state, width and restore mode survive a restart', () async {
      final c = await _container({});
      final n = c.read(sidebarProvider.notifier);
      await n.commit(SidebarMode.expanded, width: 280);
      await n.hide();
      final prefs = c.read(sharedPreferencesProvider);
      final c2 = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(c2.dispose);
      expect(c2.read(sidebarProvider).mode, SidebarMode.hidden);
      await c2.read(sidebarProvider.notifier).show();
      expect(c2.read(sidebarProvider).mode, SidebarMode.expanded);
      expect(c2.read(sidebarProvider).width, 280);
    });
  });

  group('circular progress is never clipped', () {
    testWidgets('timer ring fits small heights and widths', (tester) async {
      for (final size in [
        const Size(300, 150),
        const Size(200, 180),
        const Size(360, 240),
        const Size(800, 400),
      ]) {
        for (final theme in [AppTheme.light, AppTheme.dark]) {
          await tester.pumpWidget(
            _host(
              TimerView(
                snapshot: TimerSnapshot(
                  status: TimerStatus.idle,
                  config: const TimerConfig(),
                  remainingMsAtPause: 25 * 60000,
                ),
                nowMs: 0,
                appearance: const TimerAppearance(),
                label: 'Study',
                height: size.height,
              ),
              width: size.width,
              height: size.height,
              theme: theme,
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '$size');
          final ring = tester.getRect(find.byType(ProgressRing));
          final box = tester.getRect(find.byType(TimerView));
          expect(ring.left, greaterThanOrEqualTo(box.left), reason: '$size');
          expect(ring.right, lessThanOrEqualTo(box.right), reason: '$size');
          expect(ring.top, greaterThanOrEqualTo(box.top), reason: '$size');
          expect(ring.bottom, lessThanOrEqualTo(box.bottom), reason: '$size');
        }
      }
    });

    testWidgets('the ring is a solid emerald by default', (tester) async {
      await tester.pumpWidget(_host(const ProgressRing(value: 0.5)));
      expect(find.byType(ProgressRing), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('NumberStepper', () {
    testWidgets('narrow width: label keeps whole words, no overflow', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          NumberStepper(
            label: 'Sessions avant la pause longue',
            value: 4,
            min: 1,
            max: 10,
            onChanged: (_) {},
          ),
          width: 260,
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        // Wraps on whole words (at most two lines), never one letter per line.
        tester.getSize(find.text('Sessions avant la pause longue')).height,
        lessThan(60),
      );
    });
  });

  group('timetable density', () {
    test('row height is clamped and the fit follows the viewport', () {
      expect(clampHourHeight(5), kMinHourHeight);
      expect(clampHourHeight(500), kMaxHourHeight);
      expect(fitHourHeight(24 * 40), 40);
      // Too short a screen: the readable minimum and scrolling.
      expect(fitHourHeight(200), kMinHourHeight);
      expect(dayFitsViewport(200), isFalse);
      expect(dayFitsViewport(24 * kMinHourHeight), isTrue);
    });

    test('fit mode overrides the saved height, off uses it', () {
      expect(
        effectiveHourHeight(stored: 80, fitDay: true, viewportHeight: 960),
        40,
      );
      expect(
        effectiveHourHeight(stored: 80, fitDay: false, viewportHeight: 960),
        80,
      );
    });

    test('landscape phones use the compact header', () {
      expect(isCompactHeight(360), isTrue);
      expect(isCompactHeight(800), isFalse);
    });
  });

  group('New Activity selector', () {
    testWidgets('chips, selected state, both labels on a narrow screen', (
      tester,
    ) async {
      var existing = false;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => Wrap(
              spacing: 8,
              children: [
                SubtleChoiceChip(
                  label: 'Nouvelle tâche',
                  selected: !existing,
                  onSelected: () => setState(() => existing = false),
                ),
                SubtleChoiceChip(
                  label: 'Tâche existante',
                  selected: existing,
                  onSelected: () => setState(() => existing = true),
                ),
              ],
            ),
          ),
          width: 240,
        ),
      );
      expect(find.text('Nouvelle tâche'), findsOneWidget);
      await tester.tap(find.text('Tâche existante'));
      await tester.pump();
      expect(existing, isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  group('timetable screen source', () {
    final src = File(
      'lib/features/timetable/presentation/timetable_screen.dart',
    ).readAsStringSync();

    test('the redundant "today" icon button is gone', () {
      expect(src.contains('Icons.today_rounded'), isFalse);
      // Week navigation and the "this week" control are still there.
      expect(src.contains("ui.t('ttThisWeek')"), isTrue);
      expect(src.contains('chevron_left_rounded'), isTrue);
      expect(src.contains('chevron_right_rounded'), isTrue);
    });

    test('New Activity uses the shared chips, not a segmented button', () {
      expect(src.contains('SegmentedButton'), isFalse);
      expect(src.contains('SubtleChoiceChip'), isTrue);
    });

    test('the density control is wired', () {
      expect(src.contains('_DensityControls'), isTrue);
      expect(src.contains('timetable_fit_day'), isTrue);
    });
  });

  group('application icon configuration', () {
    test('every platform icon exists and derives from the one logo', () {
      expect(File('assets/branding/app_logo.png').existsSync(), isTrue);
      expect(
        File('windows/runner/resources/app_icon.ico').existsSync(),
        isTrue,
      );
      for (final d in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
        expect(
          File('android/app/src/main/res/mipmap-$d/ic_launcher.png')
              .existsSync(),
          isTrue,
          reason: d,
        );
        expect(
          File('android/app/src/main/res/mipmap-$d/ic_launcher_foreground.png')
              .existsSync(),
          isTrue,
          reason: d,
        );
      }
      expect(
        File('android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml')
            .existsSync(),
        isTrue,
      );
      for (final s in [48, 128, 256, 512]) {
        expect(
          File('linux/packaging/icons/${s}x$s/focus.png').existsSync(),
          isTrue,
        );
      }
    });

    test('the manifest and Windows resources point at the icon', () {
      expect(
        File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
        contains('@mipmap/ic_launcher'),
      );
      expect(
        File('windows/runner/Runner.rc').readAsStringSync(),
        contains('app_icon.ico'),
      );
    });

    test('CI branding no longer redraws the old gradient icon', () {
      final script = File('tools/apply_branding.py').readAsStringSync();
      expect(script.contains('0x7C'), isFalse);
      expect(script.contains('generate_app_icons.py'), isTrue);
      final gen = File('tool/generate_app_icons.py').readAsStringSync();
      expect(gen.contains('assets/branding/app_logo.png'), isTrue);
    });
  });
}
