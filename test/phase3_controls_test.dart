import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus/core/database/app_database.dart';
import 'package:focus/core/localization/generated/app_localizations.dart';
import 'package:focus/core/routing/shell_scope.dart';
import 'package:focus/core/services/preferences_provider.dart';
import 'package:focus/core/services/secure_store.dart';
import 'package:focus/core/theme/app_theme.dart';
import 'package:focus/features/countdown/data/countdown_providers.dart';
import 'package:focus/features/pomodoro/data/history_repository.dart';
import 'package:focus/features/tasks/data/task_providers.dart';
import 'package:focus/features/tasks/presentation/priority_selector.dart';
import 'package:focus/main.dart';
import 'package:focus/shared/widgets/add_action_button.dart';
import 'package:focus/shared/widgets/subtle_choice_chip.dart';
import 'package:focus/shared/widgets/underline_tabs.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(Widget child, {double width = 400, Locale locale = const Locale('en')}) {
  return MaterialApp(
    theme: AppTheme.light,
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

Future<void> _pumpApp(WidgetTester tester, Size size, {String locale = 'en'}) async {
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

void main() {
  group('UnderlineTabs', () {
    testWidgets('reports taps and marks the selected tab', (tester) async {
      String? picked;
      await tester.pumpWidget(_host(
        UnderlineTabs<String>(
          items: const [('a', 'Today'), ('b', 'This week'), ('c', 'All')],
          value: 'a',
          onChanged: (v) => picked = v,
        ),
        width: 600,
      ));
      await tester.tap(find.text('This week'));
      expect(picked, 'b');
    });

    testWidgets('long French labels stay on one line and scroll when narrow',
        (tester) async {
      await tester.pumpWidget(_host(
        UnderlineTabs<int>(
          items: const [(0, "Aujourd'hui"), (1, 'Cette semaine'), (2, 'Toutes')],
          value: 1,
          onChanged: (_) {},
        ),
        width: 220,
      ));
      expect(tester.takeException(), isNull);
      final oneLine = tester.getSize(find.text("Aujourd'hui")).height;
      expect(tester.getSize(find.text('Cette semaine')).height, oneLine);
      // The row is wider than the viewport, so it scrolls.
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      await tester.drag(find.byType(SingleChildScrollView), const Offset(-150, 0));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('SubtleChoiceChip', () {
    testWidgets('selection reported, no check mark', (tester) async {
      var pending = true;
      await tester.pumpWidget(_host(
        StatefulBuilder(builder: (context, setState) {
          return Wrap(children: [
            SubtleChoiceChip(
              label: 'Pending',
              selected: pending,
              onSelected: () => setState(() => pending = true),
            ),
            SubtleChoiceChip(
              label: 'Completed',
              selected: !pending,
              onSelected: () => setState(() => pending = false),
            ),
          ]);
        }),
      ));
      expect(find.byIcon(Icons.check), findsNothing);
      await tester.tap(find.text('Completed'));
      await tester.pump();
      expect(pending, isFalse);
    });
  });

  group('PrioritySelector', () {
    testWidgets('three options share one row when there is room',
        (tester) async {
      var value = 1;
      await tester.pumpWidget(_host(
        StatefulBuilder(builder: (context, setState) {
          return PrioritySelector(
              value: value, onChanged: (v) => setState(() => value = v));
        }),
        width: 400,
      ));
      final y = tester.getCenter(find.text('Low')).dy;
      expect(tester.getCenter(find.text('Medium')).dy, y);
      expect(tester.getCenter(find.text('High')).dy, y);
      await tester.tap(find.text('High'));
      await tester.pump();
      expect(value, 2);
    });

    testWidgets('wraps instead of breaking words when very narrow',
        (tester) async {
      await tester.pumpWidget(_host(
        PrioritySelector(value: 0, onChanged: (_) {}),
        width: 170,
        locale: const Locale('fr'),
      ));
      expect(tester.takeException(), isNull);
      final h = tester.getSize(find.text('Basse')).height;
      expect(tester.getSize(find.text('Moyenne')).height, h);
      expect(tester.getSize(find.text('Haute')).height, h);
      // Not all three fit in 170px: at least one moved to another row.
      final ys = {
        tester.getCenter(find.text('Basse')).dy,
        tester.getCenter(find.text('Moyenne')).dy,
        tester.getCenter(find.text('Haute')).dy,
      };
      expect(ys.length, greaterThan(1));
    });

    for (final lang in ['fr', 'ar', 'es']) {
      testWidgets('builds without errors in $lang', (tester) async {
        for (final w in [150.0, 300.0, 600.0]) {
          await tester.pumpWidget(_host(
            PrioritySelector(value: 2, onChanged: (_) {}),
            width: w,
            locale: Locale(lang),
          ));
          expect(tester.takeException(), isNull, reason: '$lang $w');
        }
      });
    }
  });

  group('AddActionButton', () {
    testWidgets('mobile layout: round Plus button with a tooltip',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: ShellScope(
          usesBottomNav: true,
          child: Scaffold(
            floatingActionButton:
                AddActionButton(label: 'Add task', onPressed: () {}),
          ),
        ),
      ));
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.text('Add task'), findsNothing);
      expect(find.byTooltip('Add task'), findsOneWidget);
      expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    });

    testWidgets('desktop layout: extended button with a label', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: ShellScope(
          usesBottomNav: false,
          child: Scaffold(
            floatingActionButton:
                AddActionButton(label: 'Add task', onPressed: () {}),
          ),
        ),
      ));
      expect(find.text('Add task'), findsOneWidget);
    });
  });

  group('screens', () {
    testWidgets('Tasks on desktop: tabs, chips, extended Add button',
        (tester) async {
      await _pumpApp(tester, const Size(1200, 900));
      await tester.tap(find.text('Tasks').first);
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(SegmentedButton<bool>), findsNothing);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('This week'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Completed'), findsOneWidget);
      expect(find.text('Add task'), findsOneWidget);

      await tester.tap(find.text('Completed'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Tasks on mobile: compact round Add button', (tester) async {
      await _pumpApp(tester, const Size(400, 800));
      await tester.tap(find.byTooltip('Tasks'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Add task'), findsNothing);
      expect(find.byTooltip('Add task'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Countdown on mobile: compact round Add button',
        (tester) async {
      await _pumpApp(tester, const Size(400, 800));
      await tester.tap(find.byTooltip('Countdown'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Add event'), findsNothing);
      expect(find.byTooltip('Add event'), findsOneWidget);
    });

    testWidgets('French Tasks screen fits a narrow phone', (tester) async {
      await _pumpApp(tester, const Size(360, 700), locale: 'fr');
      await tester.tap(find.byTooltip('Tâches'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      expect(find.text('Cette semaine'), findsOneWidget);
    });
  });
}
