import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/pomodoro/domain/timer_config.dart';
import 'package:focus/features/pomodoro/domain/timer_engine.dart';
import 'package:focus/features/pomodoro/domain/timer_snapshot.dart';

void main() {
  // Plan: study (60 s), short break (60 s), study (60 s).
  const cfg = TimerConfig(
    studyMinutes: 1,
    shortBreakMinutes: 1,
    longBreakMinutes: 1,
    sessionsBeforeLongBreak: 2,
    cycles: 1,
  );

  test('restart keeps a partial record and begins the segment again', () {
    final s = TimerEngine.start(cfg, 0);
    final r = TimerEngine.restart(s, 10000);
    expect(r.record, isNotNull);
    expect(r.record!.actualMs, 10000);
    expect(r.record!.completed, isFalse);
    expect(r.snapshot.segmentEndsAtMs, 70000);
    expect(r.snapshot.status, TimerStatus.running);
  });

  test('restart within five seconds records nothing', () {
    final s = TimerEngine.start(cfg, 0);
    expect(TimerEngine.restart(s, 3000).record, isNull);
  });

  test('stop returns to idle and keeps the partial study time', () {
    final s = TimerEngine.start(cfg, 0);
    final r = TimerEngine.stop(s, 20000, cfg);
    expect(r.snapshot.status, TimerStatus.idle);
    expect(r.record!.actualMs, 20000);
  });

  test('skip moves to the next segment and records the partial one', () {
    final s = TimerEngine.start(cfg, 0);
    final r = TimerEngine.skip(s, 10000);
    expect(r.finished, isFalse);
    expect(r.snapshot.segmentIndex, 1);
    expect(r.record!.actualMs, 10000);
    expect(r.record!.completed, isFalse);
  });

  test('skipping the last segment finishes the plan', () {
    var s = TimerEngine.start(cfg, 0);
    s = TimerEngine.skip(s, 10000).snapshot;
    s = TimerEngine.skip(s, 20000).snapshot;
    final last = TimerEngine.skip(s, 30000);
    expect(last.finished, isTrue);
    expect(last.snapshot.status, TimerStatus.idle);
    expect(last.snapshot.finished, isTrue);
  });
}
