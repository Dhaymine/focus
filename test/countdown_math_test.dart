import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/countdown/domain/countdown_math.dart';

void main() {
  final now = DateTime(2026, 1, 1);

  test('splits the remaining time into days, hours, minutes, seconds', () {
    final r = remainingUntil(DateTime(2026, 1, 3, 1, 2, 3), now);
    expect(r.passed, isFalse);
    expect(r.days, 2);
    expect(r.hours, 1);
    expect(r.minutes, 2);
    expect(r.seconds, 3);
  });

  test('an event in the past is reported as passed', () {
    final r = remainingUntil(DateTime(2025, 12, 31), now);
    expect(r.passed, isTrue);
    expect(r.days, 0);
  });

  test('the exact moment counts as passed', () {
    expect(remainingUntil(now, now).passed, isTrue);
  });
}
