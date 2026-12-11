/// Decides where each timetable activity goes in the Excel grid, and what its
/// cell says, so that reading the file back (see `excel_timetable_parser.dart`)
/// gives the same activities. Pure Dart: no Excel, no Flutter.
///
/// The importer's rules drive every choice here:
///  * a written time range always wins over the cell's position;
///  * without one, the time is the first row's start to the last row's end;
///  * one day column holds one block per row, so activities that share a
///    half hour need cells of their own.
library;

import 'excel_layout.dart';
import 'time_range_parser.dart';
import 'timetable_models.dart';

/// One activity to write, already reduced to what the file needs.
class ExportActivity {
  const ExportActivity({
    required this.title,
    required this.weekday,
    required this.startMin,
    required this.endMin,
    required this.colorArgb,
  });

  final String title;

  /// DateTime.weekday: 1 = Monday ... 7 = Sunday.
  final int weekday;

  /// Minutes after midnight; [endMin] may be 1440 (24:00).
  final int startMin;
  final int endMin;

  /// 0xFFRRGGBB: the color the timetable shows for this activity.
  final int colorArgb;

  /// First and last grid row (0..47) the activity covers by its own time.
  int get naturalFirst => startMin ~/ ExcelLayout.slotMinutes;
  int get naturalLast =>
      (endMin - 1) ~/ ExcelLayout.slotMinutes; // 08:00-08:30 -> row 16 only

  /// True when both times fall on a 30-minute boundary, so the position alone
  /// says everything and no text range is needed.
  bool get aligned =>
      startMin % ExcelLayout.slotMinutes == 0 &&
      endMin % ExcelLayout.slotMinutes == 0;
}

/// An activity with its place in the grid.
class PlacedExport {
  const PlacedExport({
    required this.activity,
    required this.dayIndex,
    required this.firstRow,
    required this.rowCount,
    required this.writeRange,
  });

  final ExportActivity activity;

  /// 0..6, the column position in the sheet's week order.
  final int dayIndex;

  /// Grid index (0..47) of the first row, and how many rows it spans.
  final int firstRow;
  final int rowCount;

  /// The time is written in the cell (it is not aligned, or the block is not
  /// on the rows the time implies).
  final bool writeRange;

  int get lastRow => firstRow + rowCount - 1;
}

class ExportPlan {
  const ExportPlan(this.placed, this.skipped, this.moved);

  final List<PlacedExport> placed;

  /// Activities with no free cell left in their day (every one of the 48 rows
  /// taken), so they could not be written. Reported, never dropped silently.
  final List<ExportActivity> skipped;

  /// How many were written away from their own rows (shared a half hour).
  final int moved;
}

/// Places [activities] on the grid. [dayOrder] is the week order of the sheet
/// (for example 6,7,1,2,3,4,5), which always holds all seven days.
ExportPlan planExport(List<ExportActivity> activities, List<int> dayOrder) {
  final placed = <PlacedExport>[];
  final skipped = <ExportActivity>[];
  var moved = 0;

  for (var d = 0; d < dayOrder.length; d++) {
    final ofDay = <ExportActivity>[];
    for (final a in activities) {
      if (a.weekday != dayOrder[d]) continue;
      if (_valid(a)) {
        ofDay.add(a);
      } else {
        skipped.add(a); // unusable time or no title: reported, not dropped
      }
    }
    ofDay.sort((a, b) {
        final s = a.startMin.compareTo(b.startMin);
        if (s != 0) return s;
        final e = b.endMin.compareTo(a.endMin); // longer first
        return e != 0 ? e : a.title.compareTo(b.title);
      });

    final taken = List<bool>.filled(ExcelLayout.rowsPerDay, false);

    // Pass 1: activities that fit their own rows keep them. Doing this first
    // means a later, shorter activity never pushes an earlier one away.
    final pending = <ExportActivity>[];
    for (final a in ofDay) {
      if (_free(taken, a.naturalFirst, a.naturalLast)) {
        _take(taken, a.naturalFirst, a.naturalLast);
        placed.add(PlacedExport(
          activity: a,
          dayIndex: d,
          firstRow: a.naturalFirst,
          rowCount: a.naturalLast - a.naturalFirst + 1,
          writeRange: !a.aligned,
        ));
      } else {
        pending.add(a);
      }
    }

    // Pass 2: the rest go to the nearest free cells, with their time written.
    for (final a in pending) {
      final spot = _nearestFree(taken, a);
      if (spot == null) {
        skipped.add(a);
        continue;
      }
      _take(taken, spot.first, spot.first + spot.count - 1);
      moved++;
      placed.add(PlacedExport(
        activity: a,
        dayIndex: d,
        firstRow: spot.first,
        rowCount: spot.count,
        writeRange: true,
      ));
    }
  }

  placed.sort((a, b) {
    final d = a.dayIndex.compareTo(b.dayIndex);
    return d != 0 ? d : a.firstRow.compareTo(b.firstRow);
  });
  return ExportPlan(placed, skipped, moved);
}

bool _valid(ExportActivity a) =>
    a.title.trim().isNotEmpty &&
    a.startMin >= 0 &&
    a.endMin <= 1440 &&
    a.endMin > a.startMin;

bool _free(List<bool> taken, int first, int last) {
  for (var r = first; r <= last; r++) {
    if (taken[r]) return false;
  }
  return true;
}

void _take(List<bool> taken, int first, int last) {
  for (var r = first; r <= last; r++) {
    taken[r] = true;
  }
}

/// The free run of rows closest to the activity's own rows. A run may be
/// shorter than the activity (it is only a place to put the text and the
/// color; the written time is what counts).
({int first, int count})? _nearestFree(List<bool> taken, ExportActivity a) {
  final want = a.naturalLast - a.naturalFirst + 1;
  ({int first, int count})? best;
  var bestScore = 1 << 30;
  for (var len = want; len >= 1; len--) {
    for (var s = 0; s + len <= ExcelLayout.rowsPerDay; s++) {
      if (!_free(taken, s, s + len - 1)) continue;
      final e = s + len - 1;
      final gap = e < a.naturalFirst
          ? a.naturalFirst - e
          : (s > a.naturalLast ? s - a.naturalLast : 0);
      // Distance matters most; losing height costs a little.
      final score = gap * 4 + (want - len);
      if (score < bestScore) {
        bestScore = score;
        best = (first: s, count: len);
      }
    }
  }
  return best;
}

/// ":" written as the look-alike U+A789, so a title that happens to contain a
/// time ("Bus 8:15") is not read back as one. Only used when needed.
String _protectTimes(String title) => hasLooseTime(title) || _rangeLike(title)
    ? title.replaceAllMapped(
        RegExp(r'(?<=\d):(?=\d{2})'), (_) => '\uA789')
    : title;

bool _rangeLike(String s) => splitActivities(s).any((x) => x.hasRange);

/// What the cell of [p] holds: the title, then the time range when it must be
/// written ("Maths 08:00\u201310:20"; 24:00 is written for an end at midnight).
String exportCellText(PlacedExport p) {
  final a = p.activity;
  final title = _protectTimes(a.title.replaceAll(RegExp(r'\s+'), ' ').trim());
  if (!p.writeRange) return title;
  return '$title ${fmtMin(a.startMin)}\u2013${fmtMin(a.endMin)}';
}
