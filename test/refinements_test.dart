import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus/core/database/app_database.dart';
import 'package:focus/core/localization/generated/app_localizations.dart';
import 'package:focus/core/services/preferences_provider.dart';
import 'package:focus/core/services/secure_store.dart';
import 'package:focus/core/theme/app_colors.dart';
import 'package:focus/core/theme/app_theme.dart';
import 'package:focus/features/countdown/data/countdown_providers.dart';
import 'package:focus/features/home/presentation/home_date.dart';
import 'package:focus/features/pomodoro/data/history_repository.dart';
import 'package:focus/features/settings/presentation/settings_screen.dart';
import 'package:focus/features/tasks/data/task_providers.dart';
import 'package:focus/main.dart';
import 'package:focus/shared/widgets/app_logo.dart';
import 'package:focus/shared/widgets/icon_badge.dart';
import 'package:focus/shared/widgets/stat_tile.dart';
import 'package:focus/shared/widgets/theme_mode_selector.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(
  Widget child, {
  double width = 400,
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
        child: SizedBox(width: width, child: child),
      ),
    ),
  );
}

class _NoSecureStore implements SecureStore {
  @override
  Future<String?> read(String key) async => null;

  @override
  Future<bool> write(String key, String? value) async => true;
}

Future<void> _pumpApp(WidgetTester tester, Size size,
    {String locale = 'en'}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({'app_locale': locale});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        secureStoreProvider.overrideWithValue(_NoSecureStore()),
        tasksProvider.overrideWith((ref) => Stream.value(const <TaskRow>[])),
        subtasksProvider
            .overrideWith((ref) => Stream.value(const <SubtaskRow>[])),
        categoriesProvider
            .overrideWith((ref) => Stream.value(const <CategoryRow>[])),
        countdownsProvider
            .overrideWith((ref) => Stream.value(const <CountdownRow>[])),
        todayStudyMsProvider.overrideWith((ref) => Stream.value(0)),
      ],
      child: const FocusApp(),
    ),
  );
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

/// Width/height from the PNG header.
(int, int) _pngSize(String path) {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.sublistView(Uint8List.fromList(bytes.sublist(16, 24)));
  return (data.getUint32(0), data.getUint32(4));
}

double _contrast(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final hi = l1 > l2 ? l1 : l2;
  final lo = l1 > l2 ? l2 : l1;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('1. Theme selector responsive descriptions', () {
    const names = ['System', 'Light', 'Dark'];
    const descriptions = [
      'Follows your device appearance',
      'Always use the light theme',
      'Always use the dark theme',
    ];

    Future<void> pump(WidgetTester t, double w,
        {Locale locale = const Locale('en')}) {
      return t.pumpWidget(_host(
        ThemeModeSelector(value: ThemeMode.system, onChanged: (_) {}),
        width: w,
        locale: locale,
      ));
    }

    testWidgets('descriptions shown when they fit in two lines',
        (tester) async {
      // Stacked layout: the tile gets the full width (the test font is much
      // wider than the real one, so this is a width where two lines suffice).
      await pump(tester, 420);
      for (final d in descriptions) {
        expect(find.text(d), findsOneWidget);
      }
      for (final n in names) {
        expect(find.text(n), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('descriptions disappear when they would need three lines, '
        'names and icons stay', (tester) async {
      await pump(tester, 540); // three narrow tiles side by side
      for (final d in descriptions) {
        expect(find.text(d), findsNothing);
      }
      for (final n in names) {
        expect(find.text(n), findsOneWidget);
      }
      expect(find.byIcon(Icons.desktop_windows_outlined), findsOneWidget);
      expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);
      expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('names are visible and nothing overflows at every width',
        (tester) async {
      for (var w = 200.0; w <= 1000; w += 40) {
        await pump(tester, w);
        for (final n in names) {
          expect(find.text(n), findsOneWidget, reason: '$n at $w');
        }
        expect(tester.takeException(), isNull, reason: 'width $w');
      }
    });

    testWidgets('descriptions are all shown or all hidden', (tester) async {
      for (var w = 200.0; w <= 1000; w += 20) {
        await pump(tester, w);
        final shown = [
          for (final d in descriptions) find.text(d).evaluate().length,
        ].reduce((a, b) => a + b);
        expect(shown == 0 || shown == 3, isTrue, reason: 'width $w: $shown');
      }
    });

    testWidgets('a description never takes more than two lines',
        (tester) async {
      for (var w = 200.0; w <= 1000; w += 40) {
        await pump(tester, w);
        final desc = find.text(descriptions[0]);
        if (desc.evaluate().isEmpty) continue;
        final lineHeight = tester
            .renderObject<RenderParagraph>(desc)
            .getFullHeightForCaret(const TextPosition(offset: 0));
        expect(tester.getSize(desc).height, lessThanOrEqualTo(lineHeight * 2 + 1),
            reason: 'width $w');
      }
    });

    for (final lang in ['fr', 'ar', 'es']) {
      testWidgets('$lang: consistent, no errors', (tester) async {
        for (var w = 200.0; w <= 900; w += 50) {
          await pump(tester, w, locale: Locale(lang));
          expect(tester.takeException(), isNull, reason: '$lang $w');
          expect(find.byIcon(Icons.desktop_windows_outlined), findsOneWidget);
        }
      });
    }
  });

  group('2. General card icons', () {
    test('badge colors contrast strongly in both themes', () {
      expect(_contrast(AppPalette.light.textPrimary, AppPalette.light.surface),
          greaterThan(12));
      expect(_contrast(AppPalette.dark.textPrimary, AppPalette.dark.surface),
          greaterThan(12));
    });

    testWidgets('light theme: dark badge, white icon, no purple',
        (tester) async {
      await tester.pumpWidget(_host(
        const StatTile(icon: Icons.timer_outlined, label: 'Focus', value: '1'),
        theme: AppTheme.light,
      ));
      final container = tester.widget<Container>(find.descendant(
          of: find.byType(AppIconBadge), matching: find.byType(Container)));
      final color = (container.decoration as BoxDecoration).color!;
      final icon = tester.widget<Icon>(find.descendant(
          of: find.byType(AppIconBadge), matching: find.byType(Icon)));
      expect(color, AppColors.lightText);
      expect(icon.color, AppColors.lightSurface);
      expect(icon.color, Colors.white);
      expect(color, isNot(AppColors.emerald));
      expect(icon.color, isNot(AppColors.emerald));
    });

    testWidgets('dark theme: light badge, dark icon, no purple',
        (tester) async {
      await tester.pumpWidget(_host(
        const StatTile(icon: Icons.timer_outlined, label: 'Focus', value: '1'),
        theme: AppTheme.dark,
      ));
      final container = tester.widget<Container>(find.descendant(
          of: find.byType(AppIconBadge), matching: find.byType(Container)));
      final color = (container.decoration as BoxDecoration).color!;
      final icon = tester.widget<Icon>(find.descendant(
          of: find.byType(AppIconBadge), matching: find.byType(Icon)));
      expect(color, AppColors.darkText);
      expect(icon.color, AppColors.darkSurface);
      expect(color, isNot(AppColors.emerald));
    });

    testWidgets('size and shape are the same in both themes', (tester) async {
      await tester.pumpWidget(_host(
        const AppIconBadge(icon: Icons.bar_chart_rounded),
        theme: AppTheme.light,
      ));
      final light = tester.getSize(find.byType(AppIconBadge));
      await tester.pumpWidget(_host(
        const AppIconBadge(icon: Icons.bar_chart_rounded),
        theme: AppTheme.dark,
      ));
      expect(tester.getSize(find.byType(AppIconBadge)), light);
    });

    test('status and brand colors are unchanged', () {
      expect(AppColors.success, const Color(0xFF22C55E));
      expect(AppColors.warning, const Color(0xFFF59E0B));
      expect(AppColors.danger, const Color(0xFFEF4444));
    });
  });

  group('3. Home date', () {
    testWidgets('plain text, no card, border, fill or shadow', (tester) async {
      await tester.pumpWidget(_host(
        HomeDate(now: () => DateTime(2026, 12, 11, 10)),
        width: 600,
      ));
      expect(find.text(DateFormat.yMMMMEEEEd('en').format(DateTime(2026, 12, 11))),
          findsOneWidget);
      for (final type in [Card, Material, DecoratedBox, PhysicalModel]) {
        expect(
          find.descendant(of: find.byType(HomeDate), matching: find.byType(type)),
          findsNothing,
          reason: '$type must not wrap the date',
        );
      }
      final text = tester.widget<Text>(find.byType(Text));
      expect(text.style!.fontSize, greaterThanOrEqualTo(30));
      expect(text.style!.fontWeight, FontWeight.w800);
    });

    testWidgets('readable color in light and dark themes', (tester) async {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        await tester.pumpWidget(_host(
          HomeDate(now: () => DateTime(2026, 12, 11)),
          theme: theme,
          width: 600,
        ));
        // MaterialApp animates theme changes: wait for the new theme.
        await tester.pump(const Duration(seconds: 1));
        final text = tester.widget<Text>(find.byType(Text));
        expect(
          _contrast(text.style!.color!, theme.scaffoldBackgroundColor),
          greaterThan(7),
        );
      }
    });

    testWidgets('updates itself when the calendar day changes',
        (tester) async {
      var now = DateTime(2026, 12, 11, 23, 59, 59);
      await tester.pumpWidget(_host(HomeDate(now: () => now), width: 600));
      expect(find.textContaining('11'), findsOneWidget);
      now = DateTime(2026, 12, 12, 0, 0, 1);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text(DateFormat.yMMMMEEEEd('en').format(DateTime(2026, 12, 12))),
          findsOneWidget);
    });

    for (final lang in ['en', 'fr', 'ar', 'es']) {
      testWidgets('localized format in $lang', (tester) async {
        await tester.pumpWidget(_host(
          HomeDate(now: () => DateTime(2026, 12, 11)),
          locale: Locale(lang),
          width: 600,
        ));
        expect(
          find.text(DateFormat.yMMMMEEEEd(lang).format(DateTime(2026, 12, 11))),
          findsOneWidget,
        );
        final dir = Directionality.of(tester.element(find.byType(HomeDate)));
        expect(dir, lang == 'ar' ? TextDirection.rtl : TextDirection.ltr);
      });
    }

    for (final entry in {
      'en': 'Welcome back',
      'fr': 'Bon retour',
      'es': 'Bienvenido de nuevo',
      'ar': 'مرحباً بعودتك',
    }.entries) {
      testWidgets('welcome message removed in ${entry.key}', (tester) async {
        await _pumpApp(tester, const Size(1200, 900), locale: entry.key);
        expect(find.text(entry.value), findsNothing);
        expect(find.byType(HomeDate), findsOneWidget);
      });
    }
  });

  group('4. Application icon', () {
    testWidgets('logo asset: black background, white ring and dot',
        (tester) async {
      await tester.runAsync(() async {
        final data = await rootBundle.load(AppLogo.asset);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        final image = (await codec.getNextFrame()).image;
        expect(image.width, 512);
        final raw = (await image.toByteData())!;
        Color px(int x, int y) {
          final i = (y * image.width + x) * 4;
          return Color.fromARGB(raw.getUint8(i + 3), raw.getUint8(i),
              raw.getUint8(i + 1), raw.getUint8(i + 2));
        }

        expect(px(256, 256), const Color(0xFFFFFFFF)); // the dot
        expect(px(40, 256), const Color(0xFF000000)); // background
        expect(px(256, 480), const Color(0xFF000000));
        expect(px(0, 0).a, 0); // rounded corner stays transparent
        expect(px(256, 120), const Color(0xFFFFFFFF)); // the ring (top)
      });
    });

    test('Android launcher icons have the right sizes', () {
      const sizes = {
        'mdpi': 48,
        'hdpi': 72,
        'xhdpi': 96,
        'xxhdpi': 144,
        'xxxhdpi': 192,
      };
      sizes.forEach((density, size) {
        expect(
          _pngSize('android/app/src/main/res/mipmap-$density/ic_launcher.png'),
          (size, size),
          reason: density,
        );
      });
    });

    test('Linux icons have the right sizes', () {
      for (final s in [48, 128, 256, 512]) {
        expect(_pngSize('linux/packaging/icons/${s}x$s/focus.png'), (s, s));
      }
    });

    test('Windows icon is a multi-size .ico', () {
      final bytes = File('windows/runner/resources/app_icon.ico').readAsBytesSync();
      expect(bytes.sublist(0, 4), [0, 0, 1, 0]);
      final count = bytes[4] | (bytes[5] << 8);
      expect(count, greaterThanOrEqualTo(4));
    });

    test('pubspec registers the logo asset', () {
      expect(File('pubspec.yaml').readAsStringSync(), contains(AppLogo.asset));
    });

    testWidgets('Settings shows the app logo, not the old bolt', (tester) async {
      await _pumpApp(tester, const Size(1200, 4000));
      await tester.tap(find.text('Settings').first);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      // Fail with a clear reason if the Settings page itself did not open
      // or threw while building.
      expect(tester.takeException(), isNull);
      expect(find.byType(SettingsScreen), findsOneWidget);

      // Matched on the asset path, whichever ImageProvider wraps it.
      final logo = find.byWidgetPredicate((w) =>
          w is Image && w.image.toString().contains(AppLogo.asset));

      // The About card is the last one in the page: scroll down if needed.
      if (logo.evaluate().isEmpty) {
        final list = find.descendant(
            of: find.byType(SettingsScreen), matching: find.byType(ListView));
        await tester.drag(list.first, const Offset(0, -5000));
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(logo, findsOneWidget);
      expect(find.byIcon(Icons.bolt_rounded), findsNothing);
    });
  });
}
