import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/pomodoro/presentation/timer_view.dart';

void main() {
  test('formats minutes and seconds', () {
    expect(TimerView.format(61000), '01:01');
    expect(TimerView.format(0), '00:00');
  });

  test('shows hours from one hour up', () {
    expect(TimerView.format(3661000), '1:01:01');
  });

  test('rounds a partial second up so the timer never shows 00:00 early', () {
    expect(TimerView.format(500), '00:01');
  });
}
