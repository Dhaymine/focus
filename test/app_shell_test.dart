import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus/core/database/app_database.dart';
import 'package:focus/core/services/app_settings.dart';
import 'package:focus/core/services/preferences_provider.dart';
import 'package:focus/core/theme/app_colors.dart';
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
    // Desktop: the redundant title row is gone and the overflow menu now
    // lives in the week toolbar.
    expect(find.byType(AppBar), findsNothing);
    expect(find.byType(PopupMenuButton<String>), findsOneWidget);
  });

  // Found by key, not by tooltip: the tooltip text is localized.
  final handleFinder = find.byKey(const ValueKey('sidebar-resize-handle'));
  double handleX(WidgetTester tester) => tester.getCenter(handleFinder).dx;

  testWidgets('expanded sidebar shows labels and a Hide button',
      (tester) async {
    await _pump(tester, size: const Size(1200, 900));
    expect(find.text('Statistics'), findsWidgets);
    expect(find.text('Hide'), findsOneWidget);
    // The lightning-bolt logo and the mode menu are gone.
    expect(find.byIcon(Icons.bolt_rounded), findsNothing);
    expect(find.byIcon(Icons.view_sidebar_outlined), findsNothing);
    expect(find.byType(PopupMenuButton<SidebarMode>), findsNothing);
  });

  testWidgets('Timetable uses the calendar icon', (tester) async {
    await _pump(tester, size: const Size(1200, 900));
    expect(find.byIcon(Icons.calendar_month_outlined), findsOneWidget);
    expect(find.byIcon(Icons.calendar_view_week_outlined), findsNothing);
    expect(find.byIcon(Icons.calendar_view_week_rounded), findsNothing);
  });

  testWidgets('saved compact mode shows icons only with an icon Hide button',
      (tester) async {
    await _pump(tester,
        size: const Size(1200, 900), prefsValues: {'sidebar_mode': 'compact'});
    expect(find.text('Statistics'), findsNothing);
    expect(find.byTooltip('Statistics'), findsOneWidget);
    expect(find.text('Hide'), findsNothing);
    expect(find.byTooltip('Hide'), findsOneWidget);
    expect(handleX(tester), closeTo(SidebarState.compactWidth, 1));
  });

  testWidgets('dragging inward switches to icons only, then hides',
      (tester) async {
    final prefs = await _pump(tester, size: const Size(1200, 900));
    expect(find.text('Statistics'), findsWidgets);

    // Below the label threshold: labels go, icons stay.
    await tester.drag(find.byTooltip('Resize sidebar'), const Offset(-110, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Statistics'), findsNothing);
    expect(find.byTooltip('Statistics'), findsOneWidget);
    expect(handleX(tester), closeTo(SidebarState.compactWidth, 1));
    expect(prefs.getString('sidebar_mode'), 'compact');

    // Further inward: the whole sidebar hides.
    await tester.drag(find.byTooltip('Resize sidebar'), const Offset(-200, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byTooltip('Statistics'), findsNothing);
    expect(find.byTooltip('Resize sidebar'), findsNothing);
    expect(find.byTooltip('Show sidebar'), findsOneWidget);
    expect(prefs.getString('sidebar_mode'), 'hidden');
  });

  testWidgets('dragging outward grows the sidebar and saves the width',
      (tester) async {
    final prefs = await _pump(tester, size: const Size(1200, 900));
    final before = handleX(tester);
    await tester.drag(find.byTooltip('Resize sidebar'), const Offset(60, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(handleX(tester), greaterThan(before));
    expect(prefs.getDouble('sidebar_width'), greaterThan(SidebarState.defaultWidth));

    // Never beyond the maximum.
    await tester.drag(find.byTooltip('Resize sidebar'), const Offset(500, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(prefs.getDouble('sidebar_width'), SidebarState.maxWidth);
  });

  testWidgets('Hide and Show restore the last expanded width', (tester) async {
    final prefs = await _pump(tester,
        size: const Size(1200, 900), prefsValues: {'sidebar_width': 300.0});
    expect(handleX(tester), closeTo(300, 1));

    await tester.tap(find.text('Hide'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Statistics'), findsNothing);
    expect(find.byTooltip('Resize sidebar'), findsNothing);
    expect(prefs.getString('sidebar_mode'), 'hidden');
    expect(prefs.getDouble('sidebar_width'), 300);

    await tester.tap(find.byTooltip('Show sidebar'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Statistics'), findsWidgets);
    expect(handleX(tester), closeTo(300, 1));
    expect(prefs.getString('sidebar_mode'), 'expanded');
  });

  testWidgets('width is kept when hidden by dragging and shown again',
      (tester) async {
    final prefs = await _pump(tester, size: const Size(1200, 900));
    await tester.drag(find.byTooltip('Resize sidebar'), const Offset(-400, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(prefs.getString('sidebar_mode'), 'hidden');
    expect(prefs.getDouble('sidebar_width'), SidebarState.defaultWidth);

    await tester.tap(find.byTooltip('Show sidebar'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(handleX(tester), closeTo(SidebarState.defaultWidth, 1));
  });

  testWidgets('selected item uses the same blue as the mobile bar (dark/light)',
      (tester) async {
    for (final mode in ['dark', 'light']) {
      await _pump(tester,
          size: const Size(1200, 900), prefsValues: {'app_theme_mode': mode});
      final scheme = Theme.of(tester.element(find.text('Home').first)).colorScheme;
      final material = tester.widget<Material>(find
          .ancestor(of: find.text('Home').first, matching: find.byType(Material))
          .first);
      // The role the Material 3 NavigationBar indicator uses.
      expect(material.color, scheme.secondaryContainer, reason: mode);
      expect(material.color, AppColors.emerald, reason: mode);
      expect(material.color, isNot(AppColors.priorityLow), reason: mode);
    }
  });

  testWidgets('RTL: sidebar sits at the end and drag direction is mirrored',
      (tester) async {
    await _pump(tester, size: const Size(1200, 900), locale: 'ar');
    final before = handleX(tester);
    expect(before, closeTo(1200 - SidebarState.defaultWidth, 1));

    // Dragging toward the content (left in RTL) widens the sidebar.
    await tester.drag(handleFinder, const Offset(-80, 0));
    await tester.pump(const Duration(milliseconds: 300));
    expect(handleX(tester), lessThan(before));
  });

  testWidgets('mobile layout: six destinations in the bottom bar, no sidebar',
      (tester) async {
    await _pump(tester, size: const Size(400, 800));
    final bar = find.byType(NavigationBar);
    expect(bar, findsOneWidget);
    expect(find.descendant(of: bar, matching: find.byType(NavigationDestination)),
        findsNWidgets(6));
    expect(handleFinder, findsNothing);
    expect(find.text('Hide'), findsNothing);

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
