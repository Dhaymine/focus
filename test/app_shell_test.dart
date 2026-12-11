import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus/core/database/app_database.dart';
import 'package:focus/core/services/preferences_provider.dart';
import 'package:focus/core/services/secure_store.dart';
import 'package:focus/features/countdown/data/countdown_providers.dart';
import 'package:focus/features/pomodoro/data/history_repository.dart';
import 'package:focus/features/tasks/data/task_providers.dart';
import 'package:focus/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoSecureStore implements SecureStore {
  @override
  Future<String?> read(String key) async => null;

  @override
  Future<bool> write(String key, String? value) async => true;
}

Future<SharedPreferences> _pump(
  WidgetTester tester, {
  required Size size,
  String locale = 'en',
  Map<String, Object> prefsValues = const {},
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  SharedPreferences.setMockInitialValues({'app_locale': locale, ...prefsValues});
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
  final error = tester.takeException();
  if (error != null) fail('Exception while building the app: $error');
  return prefs;
}

void main() {
  testWidgets('desktop sidebar lists six destinations, Timetable after Tasks',
      (tester) async {
    await _pump(tester, size: const Size(1200, 900));
    for (final label in [
      'Home',
      'Focus',
      'Tasks',
      'Timetable',
      'Countdown',
      'Statistics',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    final tasksY = tester.getCenter(find.text('Tasks').first).dy;
    final timetableY = tester.getCenter(find.text('Timetable').first).dy;
    final countdownY = tester.getCenter(find.text('Countdown').first).dy;
    expect(timetableY, greaterThan(tasksY));
    expect(timetableY, lessThan(countdownY));
  });

  testWidgets('Timetable opens as its own destination, not from Tasks',
      (tester) async {
    await _pump(tester, size: const Size(1200, 900));
    await tester.tap(find.text('Tasks').first);
    await tester.pump(const Duration(milliseconds: 600));
    // The old button inside Tasks is gone.
    expect(find.widgetWithText(OutlinedButton, 'Timetable'), findsNothing);

    await tester.tap(find.text('Timetable').first);
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Timetable')),
        findsOneWidget);
  });

  testWidgets('compact mode shows icons only; mode is saved', (tester) async {
    final prefs = await _pump(tester,
        size: const Size(1200, 900), prefsValues: {'sidebar_mode': 'compact'});
    expect(find.text('Statistics'), findsNothing);
    expect(find.byTooltip('Statistics'), findsOneWidget);
    expect(prefs.getString('sidebar_mode'), 'compact');
  });

  testWidgets('hidden sidebar gives the content the full width and can be '
      'shown again', (tester) async {
    final prefs = await _pump(tester,
        size: const Size(1200, 900), prefsValues: {'sidebar_mode': 'hidden'});
    expect(find.text('Statistics'), findsNothing);
    final show = find.byTooltip('Show sidebar');
    expect(show, findsOneWidget);

    await tester.tap(show);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Statistics'), findsWidgets);
    expect(prefs.getString('sidebar_mode'), 'expanded');
  });

  testWidgets('dragging the sidebar edge resizes it and saves the width',
      (tester) async {
    final prefs = await _pump(tester, size: const Size(1200, 900));
    final handle = find.byTooltip('Resize sidebar');
    expect(handle, findsOneWidget);
    await tester.drag(handle, const Offset(60, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(prefs.getDouble('sidebar_width'), closeTo(300, 1));

    // Never beyond the maximum.
    await tester.drag(find.byTooltip('Resize sidebar'), const Offset(500, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(prefs.getDouble('sidebar_width'), 360);
  });

  testWidgets('mobile layout: six destinations in the bottom bar, no sidebar',
      (tester) async {
    await _pump(tester, size: const Size(400, 800));
    final bar = find.byType(NavigationBar);
    expect(bar, findsOneWidget);
    expect(find.descendant(of: bar, matching: find.byType(NavigationDestination)),
        findsNWidgets(6));
    expect(find.byTooltip('Resize sidebar'), findsNothing);

    await tester.tap(find.byTooltip('Timetable'));
    await tester.pump(const Duration(milliseconds: 600));
    // Only the Timetable's own app bar is shown, and Settings is reachable.
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.byTooltip('Settings'), findsOneWidget);
  });

  testWidgets('French and Arabic builds the shell without layout errors',
      (tester) async {
    await _pump(tester, size: const Size(1000, 800), locale: 'fr');
    await _pump(tester, size: const Size(400, 800), locale: 'fr');
    await _pump(tester, size: const Size(1000, 800), locale: 'ar');
    await _pump(tester, size: const Size(400, 800), locale: 'ar');
  });
}
