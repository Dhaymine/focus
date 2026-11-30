/// Result of reconciling a task's timetable slot with an edit made in the
/// task list. [start]/[end] null means the task is not scheduled.
class ScheduleUpdate {
  const ScheduleUpdate({this.start, this.end, this.deadline, this.estimate});

  final DateTime? start;
  final DateTime? end;
  final DateTime? deadline;
  final int? estimate;

  bool get scheduled => start != null && end != null;
}

/// Keeps the slot and the task fields consistent when the task list edits
/// the deadline or the estimated time:
///  - deadline cleared: the task leaves the timetable
///  - deadline moved: the slot moves there and keeps its duration
///  - estimate changed: the slot's end changes (never past midnight)
ScheduleUpdate reconcileSchedule({
  required DateTime? oldStart,
  required DateTime? oldEnd,
  required DateTime? oldDeadline,
  required int? oldEstimate,
  required DateTime? newDeadline,
  required int? newEstimate,
}) {
  if (oldStart == null || oldEnd == null) {
    return ScheduleUpdate(deadline: newDeadline, estimate: newEstimate);
  }
  final dur = oldEnd.difference(oldStart);

  if (newDeadline == null) {
    return ScheduleUpdate(deadline: null, estimate: newEstimate);
  }

  if (newDeadline != oldDeadline) {
    final end = newDeadline;
    // An end exactly at 00:00 means 24:00 of the previous day.
    final dayStart = (end.hour == 0 && end.minute == 0)
        ? DateTime(end.year, end.month, end.day - 1)
        : DateTime(end.year, end.month, end.day);
    var start = end.subtract(dur);
    if (start.isBefore(dayStart)) start = dayStart;
    if (!end.isAfter(start)) {
      return ScheduleUpdate(deadline: newDeadline, estimate: newEstimate);
    }
    return ScheduleUpdate(
      start: start,
      end: end,
      deadline: end,
      estimate: end.difference(start).inMinutes,
    );
  }

  if (newEstimate != null &&
      newEstimate > 0 &&
      newEstimate != oldEstimate &&
      newEstimate != dur.inMinutes) {
    var end = oldStart.add(Duration(minutes: newEstimate));
    final limit =
        DateTime(oldStart.year, oldStart.month, oldStart.day + 1);
    if (end.isAfter(limit)) end = limit;
    return ScheduleUpdate(
      start: oldStart,
      end: end,
      deadline: end,
      estimate: end.difference(oldStart).inMinutes,
    );
  }

  return ScheduleUpdate(
    start: oldStart,
    end: oldEnd,
    deadline: newDeadline,
    estimate: newEstimate,
  );
}
