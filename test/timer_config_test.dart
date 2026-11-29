import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/pomodoro/domain/timer_config.dart';

void main() {
  test('long durations in hours survive a JSON round trip', () {
    const c = TimerConfig(
      studyMinutes: 300,
      shortBreakMinutes: 90,
      longBreakMinutes: 200,
    );
    final r = TimerConfig.fromJson(c.toJson());
    expect(r.studyMinutes, 300);
    expect(r.shortBreakMinutes, 90);
    expect(r.longBreakMinutes, 200);
  });

  test('values above the limits are clamped', () {
    final r = TimerConfig.fromJson({
      'studyMinutes': 5000,
      'shortBreakMinutes': 5000,
      'longBreakMinutes': 5000,
    });
    expect(r.studyMinutes, 720);
    expect(r.shortBreakMinutes, 240);
    expect(r.longBreakMinutes, 480);
  });
}
