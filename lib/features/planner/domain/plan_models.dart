/// Days in display order: Saturday first in Arabic, Monday first otherwise.
List<int> weekdayOrder(String lang) =>
    lang == 'ar' ? const [6, 7, 1, 2, 3, 4, 5] : const [1, 2, 3, 4, 5, 6, 7];

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// A planned task that repeats every week on [days] (DateTime.weekday, 1 = Monday).
/// [done] holds the dates (yyyy-MM-dd) already moved to the task list.
class PlanItem {
  const PlanItem({
    required this.id,
    required this.title,
    this.description = '',
    this.days = const [1, 2, 3, 4, 5],
    this.timeMin,
    this.priority = 1,
    this.auto = false,
    this.enabled = true,
    this.done = const [],
  });

  final String id;
  final String title;
  final String description;
  final List<int> days;

  /// Minutes from midnight, or null for "no time".
  final int? timeMin;
  final int priority;

  /// Move to the task list automatically on the day itself.
  final bool auto;
  final bool enabled;
  final List<String> done;

  PlanItem copyWith({
    String? title,
    String? description,
    List<int>? days,
    int? timeMin,
    bool clearTime = false,
    int? priority,
    bool? auto,
    bool? enabled,
    List<String>? done,
  }) =>
      PlanItem(
        id: id,
        title: title ?? this.title,
        description: description ?? this.description,
        days: days ?? this.days,
        timeMin: clearTime ? null : (timeMin ?? this.timeMin),
        priority: priority ?? this.priority,
        auto: auto ?? this.auto,
        enabled: enabled ?? this.enabled,
        done: done ?? this.done,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'desc': description,
        'days': days,
        'time': timeMin,
        'priority': priority,
        'auto': auto,
        'enabled': enabled,
        'done': done,
      };

  static PlanItem? tryFromJson(dynamic j) {
    try {
      final m = j as Map;
      return PlanItem(
        id: m['id'] as String,
        title: m['title'] as String,
        description: (m['desc'] as String?) ?? '',
        days: [
          for (final d in (m['days'] as List? ?? const []))
            if (d is num && d >= 1 && d <= 7) d.toInt(),
        ],
        timeMin: (m['time'] as num?)?.toInt().clamp(0, 1439),
        priority: ((m['priority'] as num?) ?? 1).toInt().clamp(0, 2),
        auto: m['auto'] == true,
        enabled: m['enabled'] != false,
        done: [
          for (final k in (m['done'] as List? ?? const []))
            if (k is String) k,
        ],
      );
    } catch (_) {
      return null;
    }
  }
}

class PlanOccurrence {
  const PlanOccurrence(this.item, this.date);

  final PlanItem item;

  /// Midnight of the day.
  final DateTime date;

  String get key => dateKey(date);
  bool get isDone => item.done.contains(key);

  /// Deadline of the task created from this occurrence.
  DateTime get due {
    final t = item.timeMin ?? 1439;
    return DateTime(date.year, date.month, date.day, t ~/ 60, t % 60);
  }
}

/// Occurrences of enabled items from today for [days] days, sorted by date,
/// then time (items without a time last), then title.
List<PlanOccurrence> occurrencesFrom(
  List<PlanItem> items,
  DateTime now, {
  int days = 7,
}) {
  final out = <PlanOccurrence>[];
  for (var i = 0; i < days; i++) {
    final d = DateTime(now.year, now.month, now.day + i);
    for (final it in items) {
      if (it.enabled && it.days.contains(d.weekday)) {
        out.add(PlanOccurrence(it, d));
      }
    }
  }
  out.sort((a, b) {
    final c = a.date.compareTo(b.date);
    if (c != 0) return c;
    final ta = a.item.timeMin ?? 1440;
    final tb = b.item.timeMin ?? 1440;
    if (ta != tb) return ta.compareTo(tb);
    return a.item.title.compareTo(b.item.title);
  });
  return out;
}
