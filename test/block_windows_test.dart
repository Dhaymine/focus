import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/focus/domain/block_windows.dart';
import 'package:focus/features/pomodoro/domain/timer_config.dart';
import 'package:focus/features/pomodoro/domain/timer_engine.dart';

void main() {
  // Plan: study (0-60s), short break (60-120s), study (120-180s).
  const cfg = TimerConfig(
    studyMinutes: 1,
    shortBreakMinutes: 1,
    longBreakMinutes: 1,
    sessionsBeforeLongBreak: 2,
    cycles: 1,
  );

  test('study-only windows skip the breaks', () {
    final s = TimerEngine.start(cfg, 0);
    expect(
      pomodoroWindows(s, includeBreaks: false),
      const [BlockWindow(0, 60000), BlockWindow(120000, 180000)],
    );
  });

  test('with breaks the whole run is one window', () {
    final s = TimerEngine.start(cfg, 0);
    expect(
      pomodoroWindows(s, includeBreaks: true),
      const [BlockWindow(0, 180000)],
    );
  });

  test('a paused or idle timer blocks nothing', () {
    final s = TimerEngine.start(cfg, 0);
    expect(pomodoroWindows(TimerEngine.pause(s, 10000), includeBreaks: true),
        isEmpty);
    expect(pomodoroWindows(TimerEngine.idle(cfg), includeBreaks: true),
        isEmpty);
  });

  test('without automatic transitions only the current segment counts', () {
    final s = TimerEngine.start(cfg.copyWith(autoTransition: false), 0);
    expect(
      pomodoroWindows(s, includeBreaks: false),
      const [BlockWindow(0, 60000)],
    );
  });

  test('mergeWindows sorts and merges overlaps', () {
    expect(
      mergeWindows(const [
        BlockWindow(5, 10),
        BlockWindow(0, 6),
        BlockWindow(20, 30),
      ]),
      const [BlockWindow(0, 10), BlockWindow(20, 30)],
    );
  });
}
