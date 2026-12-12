import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus/core/database/app_database.dart';
import 'package:focus/core/localization/generated/app_localizations.dart';
import 'package:focus/core/services/preferences_provider.dart';
import 'package:focus/core/theme/app_colors.dart';
import 'package:focus/core/theme/app_theme.dart';
import 'package:focus/features/statistics/data/stats_providers.dart';
import 'package:focus/features/statistics/domain/stats_calculator.dart';
import 'package:focus/features/statistics/presentation/statistics_screen.dart';
import 'package:focus/features/tasks/data/task_providers.dart';
import 'package:focus/shared/widgets/responsive_grid.dart';
import 'package:focus/shared/widgets/stat_tile.dart';
import 'package:focus/shared/widgets/underline_tabs.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpStats(
  WidgetTester tester, {
  required double width,
  Locale locale = const Locale('en'),
  Brightness brightness = Brightness.light,
}) async {
  // A window big enough for every tested width, and tall enough that the
  // lazy list builds the charts below the cards.
  tester.view.physicalSize = const Size(1500, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        studyEntriesProvider.overrideWith(
          (ref) => Stream.value(const <StudyEntry>[]),
        ),
        tasksProvider.overrideWith((ref) => Stream.value(const <TaskRow>[])),
      ],
      child: MaterialApp(
        theme: brightness == Brightness.light ? AppTheme.light : AppTheme.dark,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              height: 3200,
              child: const StatisticsScreen(),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

/// Number of cards on each visual row, top to bottom.
List<int> _rows(WidgetTester tester) {
  final tops = <double, int>{};
  for (final e in find.byType(StatTile).evaluate()) {
    final y = tester.getTopLeft(find.byWidget(e.widget)).dy.roundToDouble();
    tops[y] = (tops[y] ?? 0) + 1;
  }
  final keys = tops.keys.toList()..sort();
  return [for (final k in keys) tops[k]!];
}

void main() {
  group('ResponsiveGrid.balancedColumns', () {
    int cols(double w, {int n = 10, double min = 190}) =>
        ResponsiveGrid.balancedColumns(
          count: n,
          width: w,
          minItemWidth: min,
          spacing: 16,
        );

    test('ten cards: two even rows when five columns fit', () {
      expect(cols(1060), 5);
    });

    test('ten cards: a narrower area drops to two columns, not 3+3+3+1', () {
      expect(cols(700), 2);
      expect(cols(620), 2);
    });

    test('phone width gives one column', () {
      expect(cols(330), 1);
    });

    test('never leaves a single card alone on the last row', () {
      for (final n in [5, 7, 8, 9, 10, 11]) {
        for (var w = 300.0; w <= 1400; w += 10) {
          final c = cols(w, n: n);
          if (c > 1 && n > c) {
            expect(n % c, isNot(1), reason: 'n=$n width=$w columns=$c');
          }
        }
      }
    });

    test('cards never get narrower than the minimum', () {
      for (var w = 200.0; w <= 1400; w += 10) {
        final c = cols(w);
        final itemWidth = (w - 16 * (c - 1)) / c;
        if (c > 1) expect(itemWidth, greaterThanOrEqualTo(190), reason: '$w');
      }
    });
  });

  group('ResponsiveGrid default behavior is unchanged', () {
    testWidgets('equal columns by minimum width', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 700,
              child: ResponsiveGrid(
                minItemWidth: 300,
                children: [
                  for (var i = 0; i < 3; i++) const SizedBox(height: 50),
                ],
              ),
            ),
          ),
        ),
      );
      final sizes = find.byType(SizedBox).evaluate().length;
      expect(sizes, greaterThan(3));
      expect(find.byType(Wrap), findsOneWidget);
    });
  });

  group('Statistics screen', () {
    testWidgets(
      'range selector is the shared underline tabs, under the heading',
      (tester) async {
        await _pumpStats(tester, width: 900);
        expect(find.byType(SegmentedButton<int>), findsNothing);
        expect(find.byType(UnderlineTabs<int>), findsOneWidget);
        final heading = tester.getCenter(find.text('Trends'));
        final seven = tester.getCenter(find.text('7 days'));
        final thirty = tester.getCenter(find.text('30 days'));
        expect(seven.dy, greaterThan(heading.dy));
        // Compact and aligned on one row.
        expect(thirty.dy, seven.dy);
        expect(thirty.dx - seven.dx, lessThan(160));
      },
    );

    testWidgets('the selected range has the emerald underline', (tester) async {
      await _pumpStats(tester, width: 900);
      final tab = find
          .ancestor(of: find.text('7 days'), matching: find.byType(Container))
          .first;
      final box = tester.widget<Container>(tab).decoration as BoxDecoration;
      expect((box.border as Border).bottom.color, AppColors.emerald);
    });

    testWidgets('tabs stay reachable on a very narrow screen', (tester) async {
      await _pumpStats(tester, width: 260);
      expect(tester.takeException(), isNull);
      expect(find.text('7 days'), findsOneWidget);
      await tester.ensureVisible(find.text('30 days'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('one selector still drives both charts', (tester) async {
      await _pumpStats(tester, width: 900);
      List<int> lengths() => [
        for (final c in tester.widgetList<BarChart>(find.byType(BarChart)))
          c.data.barGroups.length,
      ];
      expect(lengths(), [7, 7]);
      await tester.tap(find.text('30 days'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(lengths(), [30, 30]);
      await tester.tap(find.text('7 days'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(lengths(), [7, 7]);
    });

    testWidgets('ten cards, no orphan row, equal widths at many widths', (
      tester,
    ) async {
      for (final w in [320.0, 500.0, 700.0, 900.0, 1100.0, 1400.0]) {
        await _pumpStats(tester, width: w);
        expect(find.byType(StatTile), findsNWidgets(10));
        final rows = _rows(tester);
        expect(rows.fold<int>(0, (a, b) => a + b), 10);
        // One card per row (phone width) is a plain list, not an orphan.
        if (rows.length > 1 && rows.first > 1) {
          expect(rows.last, isNot(1), reason: 'orphan at width $w: $rows');
        }
        final widths = {
          for (final e in find.byType(StatTile).evaluate())
            tester.getSize(find.byWidget(e.widget)).width.roundToDouble(),
        };
        expect(widths.length, 1, reason: 'unequal card widths at $w');
        expect(tester.takeException(), isNull, reason: 'width $w');
      }
    });

    testWidgets('card columns follow the available width live', (tester) async {
      await _pumpStats(tester, width: 1100);
      final wide = _rows(tester).first;
      await _pumpStats(tester, width: 520);
      final narrow = _rows(tester).first;
      expect(narrow, lessThan(wide));
    });

    testWidgets('charts keep a sensible size at any width', (tester) async {
      for (final w in [320.0, 600.0, 1100.0]) {
        await _pumpStats(tester, width: w);
        for (final e in find.byType(BarChart).evaluate()) {
          final size = tester.getSize(find.byWidget(e.widget));
          expect(size.height, inInclusiveRange(180, 280), reason: 'width $w');
          expect(size.width, lessThanOrEqualTo(w), reason: 'width $w');
        }
      }
    });

    for (final lang in ['fr', 'ar', 'es']) {
      testWidgets('$lang: no overflow at narrow and wide widths', (
        tester,
      ) async {
        for (final w in [300.0, 700.0, 1100.0]) {
          await _pumpStats(
            tester,
            width: w,
            locale: Locale(lang),
            brightness: Brightness.dark,
          );
          expect(tester.takeException(), isNull, reason: '$lang $w');
        }
      });
    }
  });
}
