import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/planner/domain/plan_models.dart';

void main() {
  // 2026-11-30 is a Monday.
  final now = DateTime(2026, 11, 30, 12);

  test('only chosen weekdays appear and today is included', () {
    const item = PlanItem(id: 'a', title: 'Math', days: [1, 3]);
    final occ = occurrencesFrom([item], now, days: 7);
    expect(occ.map((o) => o.key).toList(), ['2026-11-30', '2026-12-02']);
  });

  test('a disabled item has no occurrences', () {
    const item = PlanItem(id: 'a', title: 'x', enabled: false);
    expect(occurrencesFrom([item], now), isEmpty);
  });

  test('done dates are remembered per occurrence', () {
    const item = PlanItem(id: 'a', title: 'x', days: [1], done: ['2026-11-30']);
    final occ = occurrencesFrom([item], now, days: 8);
    expect(occ.length, 2); // 30 Nov and 7 Dec
    expect(occ.first.isDone, isTrue);
    expect(occ.last.isDone, isFalse);
  });

  test('due date uses the time, or the end of the day without one', () {
    const timed = PlanItem(id: 'a', title: 't', days: [1], timeMin: 570);
    const plain = PlanItem(id: 'b', title: 'p', days: [1]);
    final o = occurrencesFrom([timed, plain], now, days: 1);
    expect(o.first.item.id, 'a'); // timed first
    expect(o.first.due, DateTime(2026, 11, 30, 9, 30));
    expect(o.last.due, DateTime(2026, 11, 30, 23, 59));
  });

  test('item survives a JSON round trip', () {
    const item = PlanItem(
      id: 'a',
      title: 'Read',
      days: [2, 4],
      timeMin: 600,
      priority: 2,
      auto: true,
      done: ['2026-11-24'],
    );
    final r = PlanItem.tryFromJson(item.toJson())!;
    expect(r.title, 'Read');
    expect(r.days, [2, 4]);
    expect(r.timeMin, 600);
    expect(r.auto, isTrue);
    expect(r.done, ['2026-11-24']);
  });
}
