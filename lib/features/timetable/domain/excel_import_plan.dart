/// Turns what was read from the Excel file into a plan the user can check
/// before anything is written: dates in the chosen week, overlaps, and how the
/// activities relate to those already in that week. Pure Dart.
library;

import 'excel_import_models.dart';

/// What to do with the activities already in the chosen week.
enum ImportMode {
  /// Keep them and add the imported ones.
  add,

  /// Take them out of the timetable first (their tasks stay), then add.
  replace,
}

/// A timetable slot already in the chosen week.
class ExistingSlot {
  const ExistingSlot({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
  });

  final String id;
  final String title;
  final DateTime start;
  final DateTime end;
}

/// An imported activity placed on a real date.
class PlannedActivity {
  const PlannedActivity({
    required this.source,
    required this.start,
    required this.end,
  });

  final ImportedActivity source;
  final DateTime start;

  /// For an activity that ends at 24:00 this is 00:00 of the next day, the same
  /// way the timetable stores it.
  final DateTime end;

  String get title => source.title;
  int? get colorArgb => source.colorArgb;
}

/// Two imported activities that share time on the same day.
class SlotOverlap {
  const SlotOverlap(this.first, this.second);

  final PlannedActivity first;
  final PlannedActivity second;

  int get minutes {
    final stop = first.end.isBefore(second.end) ? first.end : second.end;
    return stop.difference(second.start).inMinutes;
  }
}

class OverlapReport {
  const OverlapReport(this.total, this.shown);

  static const OverlapReport none = OverlapReport(0, []);

  /// How many overlapping pairs there are.
  final int total;

  /// The first few of them, enough to list (never an unbounded list).
  final List<SlotOverlap> shown;
}

/// How the imported activities relate to the ones already in the week.
class ExistingConflicts {
  const ExistingConflicts({this.overlapping = 0, this.identical = 0});

  static const ExistingConflicts none = ExistingConflicts();

  /// Imported activities that share time with an existing one.
  final int overlapping;

  /// Imported activities that are the same as an existing one (same name and
  /// the same start and end): importing the file twice does this.
  final int identical;
}

class ImportPlan {
  const ImportPlan({
    required this.weekStart,
    required this.mode,
    required this.activities,
    required this.overlaps,
    required this.existingCount,
    required this.conflicts,
  });

  final DateTime weekStart;
  final ImportMode mode;
  final List<PlannedActivity> activities;

  /// Overlaps among the imported activities themselves.
  final OverlapReport overlaps;

  /// Activities already in the week.
  final int existingCount;

  /// Against existing activities; empty when they are being replaced.
  final ExistingConflicts conflicts;

  /// What would be taken out of the timetable: all existing ones when
  /// replacing, none when adding.
  int get replacedCount => mode == ImportMode.replace ? existingCount : 0;

  bool get canImport => activities.isNotEmpty;
}

/// The date in the 7 days starting at [weekStart] that falls on [weekday]
/// (1 = Monday ... 7 = Sunday). Works for any first day of the week.
DateTime dateOfWeekday(DateTime weekStart, int weekday) {
  for (var i = 0; i < 7; i++) {
    final d = DateTime(weekStart.year, weekStart.month, weekStart.day + i);
    if (d.weekday == weekday) return d;
  }
  return DateTime(weekStart.year, weekStart.month, weekStart.day);
}

/// [minute] after midnight on [day]; 1440 is 00:00 of the next day, which is
/// how the timetable stores an end at 24:00.
DateTime dateAtMinute(DateTime day, int minute) =>
    DateTime(day.year, day.month, day.day, 0, minute);

/// Places the activities on the dates of the week starting at [weekStart],
/// ordered by start time.
List<PlannedActivity> planActivities(
  List<ImportedActivity> activities,
  DateTime weekStart,
) {
  final out = <PlannedActivity>[
    for (final a in activities)
      PlannedActivity(
        source: a,
        start: dateAtMinute(dateOfWeekday(weekStart, a.weekday), a.startMin),
        end: dateAtMinute(dateOfWeekday(weekStart, a.weekday), a.endMin),
      ),
  ];
  out.sort((a, b) {
    final s = a.start.compareTo(b.start);
    if (s != 0) return s;
    final e = a.end.compareTo(b.end);
    return e != 0 ? e : a.title.compareTo(b.title);
  });
  return out;
}

/// Pairs of imported activities that share time. [limit] bounds how many pairs
/// are kept for display; [OverlapReport.total] is always exact.
OverlapReport findOverlaps(List<PlannedActivity> planned, {int limit = 100}) {
  final sorted = [...planned]
    ..sort((a, b) {
      final s = a.start.compareTo(b.start);
      return s != 0 ? s : a.end.compareTo(b.end);
    });
  var total = 0;
  final shown = <SlotOverlap>[];
  for (var i = 0; i < sorted.length; i++) {
    for (var j = i + 1;
        j < sorted.length && sorted[j].start.isBefore(sorted[i].end);
        j++) {
      total++;
      if (shown.length < limit) shown.add(SlotOverlap(sorted[i], sorted[j]));
    }
  }
  return OverlapReport(total, shown);
}

String _norm(String s) =>
    s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// How the planned activities relate to the [existing] ones of the same week.
ExistingConflicts compareWithExisting(
  List<PlannedActivity> planned,
  List<ExistingSlot> existing,
) {
  var overlapping = 0;
  var identical = 0;
  for (final p in planned) {
    var isIdentical = false;
    var isOverlapping = false;
    for (final e in existing) {
      if (p.start == e.start &&
          p.end == e.end &&
          _norm(p.title) == _norm(e.title)) {
        isIdentical = true;
        break;
      }
      if (p.start.isBefore(e.end) && e.start.isBefore(p.end)) {
        isOverlapping = true;
      }
    }
    if (isIdentical) {
      identical++;
    } else if (isOverlapping) {
      overlapping++;
    }
  }
  return ExistingConflicts(overlapping: overlapping, identical: identical);
}

/// Everything the preview shows for one choice of week and mode.
///
/// [existing] are the slots already in the week starting at [weekStart]. When
/// [mode] is [ImportMode.replace] they are about to be taken out, so they are
/// not compared with the imported activities.
ImportPlan buildImportPlan({
  required ExcelImportResult result,
  required DateTime weekStart,
  required List<ExistingSlot> existing,
  required ImportMode mode,
}) {
  final planned = planActivities(result.activities, weekStart);
  return ImportPlan(
    weekStart: weekStart,
    mode: mode,
    activities: planned,
    overlaps: findOverlaps(planned),
    existingCount: existing.length,
    conflicts: mode == ImportMode.add
        ? compareWithExisting(planned, existing)
        : ExistingConflicts.none,
  );
}
