/// One finished or partial study segment, reduced to what statistics need.
class StudyEntry {
  const StudyEntry({
    required this.startMs,
    required this.endMs,
    required this.actualMs,
    required this.completed,
    this.taskId,
  });

  final int startMs;
  final int endMs;
  final int actualMs;
  final bool completed;
  final String? taskId;
}

class StatsData {
  const StatsData({
    required this.totalMs,
    required this.todayMs,
    required this.last7Ms,
    required this.last30Ms,
    required this.pomodoros,
    required this.tasksCompleted,
    required this.currentStreak,
    required this.bestStreak,
    required this.longestMs,
    required this.goalDays,
    required this.days,
    required this.studyMinutes,
    required this.tasksPerDay,
  });

  final int totalMs;
  final int todayMs;
  final int last7Ms;
  final int last30Ms;
  final int pomodoros;
  final int tasksCompleted;
  final int currentStreak;
  final int bestStreak;
  final int longestMs;

  /// Days (of the last 30) in which the daily goal was reached.
  final int goalDays;

  /// Last 30 days, oldest first. The three lists below match it one to one.
  final List<DateTime> days;
  final List<double> studyMinutes;
  final List<double> tasksPerDay;
}

DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// A session counts for the day it ended. A day "studied" has at least 1 minute.
StatsData computeStats({
  required List<StudyEntry> sessions,
  required List<DateTime> completedTaskTimes,
  required int goalMinutes,
  required DateTime now,
  int chartDays = 30,
}) {
  final today = _dayOf(now);

  final msByDay = <DateTime, int>{};
  var total = 0;
  var longest = 0;
  var pomodoros = 0;
  for (final s in sessions) {
    total += s.actualMs;
    if (s.actualMs > longest) longest = s.actualMs;
    if (s.completed) pomodoros++;
    final d = _dayOf(DateTime.fromMillisecondsSinceEpoch(s.endMs));
    msByDay[d] = (msByDay[d] ?? 0) + s.actualMs;
  }

  final tasksByDay = <DateTime, int>{};
  for (final t in completedTaskTimes) {
    final d = _dayOf(t);
    tasksByDay[d] = (tasksByDay[d] ?? 0) + 1;
  }

  final days = [
    for (var i = chartDays - 1; i >= 0; i--)
      DateTime(today.year, today.month, today.day - i),
  ];
  final studyMinutes = [for (final d in days) (msByDay[d] ?? 0) / 60000.0];
  final tasksPerDay = [for (final d in days) (tasksByDay[d] ?? 0).toDouble()];

  int sumLast(int n) => days
      .sublist(days.length - n)
      .fold<int>(0, (a, d) => a + (msByDay[d] ?? 0));

  bool studied(DateTime d) => (msByDay[d] ?? 0) >= 60000;

  var cursor =
      studied(today) ? today : DateTime(today.year, today.month, today.day - 1);
  var current = 0;
  while (studied(cursor)) {
    current++;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }

  final studiedDays = msByDay.keys.where(studied).toList()..sort();
  var best = 0;
  var run = 0;
  DateTime? prev;
  for (final d in studiedDays) {
    if (prev != null &&
        DateTime(prev.year, prev.month, prev.day + 1) == d) {
      run++;
    } else {
      run = 1;
    }
    if (run > best) best = run;
    prev = d;
  }

  final goalMs = goalMinutes * 60000;
  final goalDays = goalMs <= 0
      ? 0
      : days.where((d) => (msByDay[d] ?? 0) >= goalMs).length;

  return StatsData(
    totalMs: total,
    todayMs: msByDay[today] ?? 0,
    last7Ms: sumLast(7),
    last30Ms: sumLast(30),
    pomodoros: pomodoros,
    tasksCompleted: completedTaskTimes.length,
    currentStreak: current,
    bestStreak: best,
    longestMs: longest,
    goalDays: goalDays,
    days: days,
    studyMinutes: studyMinutes,
    tasksPerDay: tasksPerDay,
  );
}
