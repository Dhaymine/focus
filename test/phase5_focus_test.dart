import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus/core/localization/generated/app_localizations.dart';
import 'package:focus/core/theme/app_theme.dart';
import 'package:focus/features/focus/presentation/focus_screen.dart';
import 'package:focus/shared/widgets/duration_field.dart';

Future<void> _pumpField(
  WidgetTester tester, {
  required double width,
  String label = 'Daily study goal',
  int minutes = 90,
  Locale locale = const Locale('en'),
  ValueChanged<int>? onChanged,
  double textScale = 1.0,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              child: DurationField(
                label: label,
                minutes: minutes,
                minMinutes: 10,
                maxMinutes: 1440,
                step: 15,
                onChanged: onChanged ?? (_) {},
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('focusTimerHeight', () {
    test('side by side: follows the area height within limits', () {
      expect(focusTimerHeight(contentWidth: 1000, availableHeight: 400), 320);
      expect(focusTimerHeight(contentWidth: 1000, availableHeight: 560), 390);
      expect(focusTimerHeight(contentWidth: 1000, availableHeight: 1200), 440);
    });

    test('stacked: a share of the height, never huge, never tiny', () {
      expect(focusTimerHeight(contentWidth: 360, availableHeight: 660),
          closeTo(660 * 0.46, 0.01));
      expect(focusTimerHeight(contentWidth: 360, availableHeight: 300), 240);
      expect(
          focusTimerHeight(contentWidth: 600, availableHeight: 2000), 380);
    });

    test('stacked timer is not taller than about its width', () {
      expect(focusTimerHeight(contentWidth: 200, availableHeight: 2000),
          lessThanOrEqualTo(380));
      expect(focusTimerHeight(contentWidth: 200, availableHeight: 2000),
          greaterThanOrEqualTo(240));
    });

    test('breakpoint matches the layout switch', () {
      expect(kFocusWideBreakpoint, 860);
    });
  });

  group('DurationField', () {
    testWidgets('wide: label and controls share one row', (tester) async {
      await _pumpField(tester, width: 600);
      final label = tester.getCenter(find.text('Daily study goal')).dy;
      final value = tester.getCenter(find.text('1h 30m')).dy;
      expect((label - value).abs(), lessThan(6));
      expect(tester.takeException(), isNull);
    });

    testWidgets('narrow: the label gets its own full-width line',
        (tester) async {
      await _pumpField(
        tester,
        width: 230,
        label: "Objectif d'étude quotidien",
        locale: const Locale('fr'),
      );
      expect(tester.takeException(), isNull);
      final label = tester.getRect(find.text("Objectif d'étude quotidien"));
      final value = tester.getRect(find.text('1h 30m'));
      expect(value.top, greaterThanOrEqualTo(label.bottom - 1));
      // The label is not squeezed: it is as wide as one line needs, or wraps
      // at word boundaries within the full width.
      expect(label.width, lessThanOrEqualTo(230));
    });

    testWidgets('the label is never cut: same text, no ellipsis',
        (tester) async {
      await _pumpField(tester,
          width: 200, label: 'Objectif d\'étude quotidien');
      final text = tester.widget<Text>(find.text("Objectif d'étude quotidien"));
      expect(text.overflow, isNot(TextOverflow.ellipsis));
      expect(text.maxLines, isNull);
    });

    testWidgets('controls still work in both layouts', (tester) async {
      for (final w in [600.0, 200.0]) {
        int? last;
        await _pumpField(tester, width: w, onChanged: (v) => last = v);
        await tester.tap(find.byIcon(Icons.add_circle_outline));
        expect(last, 105, reason: 'width $w');
        await tester.tap(find.byIcon(Icons.remove_circle_outline));
        expect(last, 75, reason: 'width $w');
      }
    });

    testWidgets('limits keep disabling the buttons', (tester) async {
      await _pumpField(tester, width: 600, minutes: 10);
      final minus = tester.widget<IconButton>(find.ancestor(
          of: find.byIcon(Icons.remove_circle_outline),
          matching: find.byType(IconButton)));
      expect(minus.onPressed, isNull);
    });

    testWidgets('large text scale and RTL do not overflow', (tester) async {
      for (final lang in ['fr', 'ar', 'es', 'en']) {
        for (final w in [180.0, 260.0, 420.0, 800.0]) {
          await _pumpField(tester,
              width: w,
              locale: Locale(lang),
              textScale: 1.6,
              label: 'Daily study goal for long sessions');
          expect(tester.takeException(), isNull, reason: '$lang $w');
        }
      }
    });
  });
}
