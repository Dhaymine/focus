import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/tasks/domain/schedule_sync.dart';
import 'package:focus/features/timetable/domain/timetable_models.dart';

void main() {
  test('weekStartOf finds Monday and Saturday starts', () {
    // 2026-12-02 is a Wednesday.
    final wed = DateTime(2026, 12, 2, 15);
    expect(weekStartOf(wed, 1), DateTime(2026, 11, 30));
    expect(weekStartOf(wed, 6), DateTime(2026, 11, 28));
    expect(weekStartOf(DateTime(2026, 11, 30), 1), DateTime(2026, 11, 30));
  });

  test('fmtMin and slotMinutes', () {
    expect(fmtMin(65), '01:05');
    expect(fmtMin(1440), '24:00');
    final m = slotMinutes(DateTime(2026, 12, 1, 9, 15), DateTime(2026, 12, 1, 10, 0));
    expect(m.start, 555);
    expect(m.end, 600);
    final cap = slotMinutes(DateTime(2026, 12, 1, 23, 0), DateTime(2026, 12, 2, 2, 0));
    expect(cap.end, 1440);
  });

  test('overlapping slots share columns, separate ones stay alone', () {
    final r = layoutDay(const [
      SlotBox('a', 0, 60),
      SlotBox('b', 30, 90),
      SlotBox('c', 60, 120),
      SlotBox('d', 180, 240),
    ]);
    Placed p(String id) => r.firstWhere((x) => x.box.id == id);
    expect((p('a').lane, p('a').lanes), (0, 2));
    expect((p('b').lane, p('b').lanes), (1, 2));
    expect((p('c').lane, p('c').lanes), (0, 2));
    expect((p('d').lane, p('d').lanes), (0, 1));
  });

  group('reconcileSchedule', () {
    final s = DateTime(2026, 12, 1, 9);
    final e = DateTime(2026, 12, 1, 10, 30);

    ScheduleUpdate run({DateTime? deadline, int? estimate}) => reconcileSchedule(
          oldStart: s,
          oldEnd: e,
          oldDeadline: e,
          oldEstimate: 90,
          newDeadline: deadline,
          newEstimate: estimate,
        );

    test('unchanged edit keeps the slot', () {
      final u = run(deadline: e, estimate: 90);
      expect(u.start, s);
      expect(u.end, e);
    });

    test('a new deadline moves the slot and keeps its duration', () {
      final u = run(deadline: DateTime(2026, 12, 2, 12), estimate: 90);
      expect(u.start, DateTime(2026, 12, 2, 10, 30));
      expect(u.end, DateTime(2026, 12, 2, 12));
      expect(u.estimate, 90);
    });

    test('a new estimate changes the end', () {
      final u = run(deadline: e, estimate: 30);
      expect(u.start, s);
      expect(u.end, DateTime(2026, 12, 1, 9, 30));
      expect(u.deadline, DateTime(2026, 12, 1, 9, 30));
    });

    test('an estimate past midnight is capped at 24:00', () {
      final u = run(deadline: e, estimate: 2000);
      expect(u.end, DateTime(2026, 12, 2));
      expect(u.estimate, 900);
    });

    test('clearing the deadline removes the task from the timetable', () {
      final u = run(deadline: null, estimate: 90);
      expect(u.scheduled, isFalse);
    });
  });
}
