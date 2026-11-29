import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/statistics/domain/stats_calculator.dart';

StudyEntry _e(DateTime end, int minutes, {bool completed = true}) {
  return StudyEntry(
    startMs: end.subtract(Duration(minutes: minutes)).millisecondsSinceEpoch,
    endMs: end.millisecondsSinceEpoch,
    actualMs: minutes * 60000,
    completed: completed,
  );
}

StatsData _stats(
  List<StudyEntry> sessions, {
  List<DateTime> tasks = const [],
  int goal = 120,
}) {
  return computeStats(
    sessions: sessions,
    completedTaskTimes: tasks,
    goalMinutes: goal,
    now: DateTime(2026, 11, 27, 12),
  );
}

void main() {
  test('totals, windows, pomodoros and longest session', () {
    final s = _stats([
      _e(DateTime(2026, 11, 27, 10), 25),
      _e(DateTime(2026, 11, 26, 18), 50),
      _e(DateTime(2026, 10, 10, 9), 10, completed: false),
    ]);
    expect(s.totalMs, 85 * 60000);
    expect(s.todayMs, 25 * 60000);
    expect(s.last7Ms, 75 * 60000);
    expect(s.last30Ms, 75 * 60000);
    expect(s.pomodoros, 2);
    expect(s.longestMs, 50 * 60000);
  });

  test('chart lists cover 30 days and end today', () {
    final s = _stats([_e(DateTime(2026, 11, 27, 10), 25)]);
    expect(s.days.length, 30);
    expect(s.studyMinutes.length, 30);
    expect(s.days.last, DateTime(2026, 11, 27));
    expect(s.studyMinutes.last, 25.0);
  });

  test('streak continues from yesterday when today has no study yet', () {
    final s = _stats([
      _e(DateTime(2026, 11, 26, 18), 50),
      _e(DateTime(2026, 11, 25, 18), 30),
    ]);
    expect(s.currentStreak, 2);
    expect(s.bestStreak, 2);
  });

  test('a gap breaks the current streak but keeps the best one', () {
    final s = _stats([
      _e(DateTime(2026, 11, 20, 9), 30),
      _e(DateTime(2026, 11, 21, 9), 30),
      _e(DateTime(2026, 11, 22, 9), 30),
      _e(DateTime(2026, 11, 26, 9), 30),
    ]);
    expect(s.bestStreak, 3);
    expect(s.currentStreak, 1);
  });

  test('tasks are counted per completion day', () {
    final s = _stats(const [], tasks: [
      DateTime(2026, 11, 27, 9),
      DateTime(2026, 11, 27, 11),
      DateTime(2026, 11, 20, 8),
    ]);
    expect(s.tasksCompleted, 3);
    expect(s.tasksPerDay.last, 2.0);
  });

  test('goal days count the days that reached the goal', () {
    final s = _stats([
      _e(DateTime(2026, 11, 27, 10), 40),
      _e(DateTime(2026, 11, 26, 10), 20),
    ], goal: 30);
    expect(s.goalDays, 1);
  });
}
