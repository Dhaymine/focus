import 'dart:typed_data';

import '../domain/excel_import_models.dart';
import '../domain/excel_layout.dart';
import '../domain/time_range_parser.dart';
import '../domain/weekday_names.dart';
import 'xlsx/xlsx_reader.dart';

/// Reads a filled-in timetable workbook (the template this app generates, or
/// a file the app exported) into activities.
///
/// It never throws: a file that cannot be read gives a result with a
/// [ImportFailure]; a readable file gives activities plus every problem found
/// ([ImportIssue]), so nothing is dropped silently.
ExcelImportResult parseExcelTimetable(Uint8List bytes) {
  try {
    final wb = XlsxWorkbook.open(bytes);
    for (var i = 0; i < wb.sheetNames.length; i++) {
      final sheet = wb.sheet(i);
      final grid = _findGrid(sheet);
      if (grid != null) return _readSheet(wb, sheet, grid);
    }
    return const ExcelImportResult.failed(ImportFailure.notATimetable);
  } on XlsxFormatException catch (e) {
    return ExcelImportResult.failed(_failureOf(e.problem));
  } catch (_) {
    return const ExcelImportResult.failed(ImportFailure.corruptFile);
  }
}

ImportFailure _failureOf(XlsxProblem p) {
  switch (p) {
    case XlsxProblem.notAnXlsx:
      return ImportFailure.notAnXlsx;
    case XlsxProblem.unsupported:
      return ImportFailure.unsupportedFormat;
    case XlsxProblem.corrupt:
      return ImportFailure.corruptFile;
    case XlsxProblem.tooLarge:
      return ImportFailure.tooLarge;
  }
}

// A written time further than this from the cell it sits in is reported (it is
// probably a typo). Closer ones are not: putting a second activity of the same
// half hour in the nearest free cell is a documented way to fill the sheet.
const int _farMinutes = 120;

// A sheet needs at least this many time labels to count as the timetable.
const int _minLabels = 12;

final RegExp _labelRe = RegExp(
  r'^(\d{1,2}):(\d{2})\s*[-\u2010-\u2015\u2212]\s*(\d{1,2}):(\d{2})$',
);
final RegExp _markerRe = RegExp(r'days\s*=\s*([1-7]{7})');

/// The rows of the time column and what each one means.
class _Grid {
  _Grid(this.indexByRow, this.issues)
      : minRow = indexByRow.keys.reduce((a, b) => a < b ? a : b),
        maxRow = indexByRow.keys.reduce((a, b) => a > b ? a : b);

  /// Excel row -> half-hour index 0..47.
  final Map<int, int> indexByRow;
  final List<ImportIssue> issues;
  final int minRow;
  final int maxRow;
}

/// Finds the time labels in column A ("08:00–08:30"). Null when the sheet is
/// not a timetable.
_Grid? _findGrid(XlsxSheetData sheet) {
  final labelCells = sheet.cells.values
      .where((c) => c.col == ExcelLayout.timeCol && c.kind == XlsxCellKind.text)
      .toList()
    ..sort((a, b) => a.row.compareTo(b.row));

  final indexByRow = <int, int>{};
  final seen = <int>{};
  final issues = <ImportIssue>[];
  for (final c in labelCells) {
    final m = _labelRe.firstMatch(normalizeCellText(c.text).trim());
    if (m == null) continue;
    final start = int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
    final end = int.parse(m.group(3)!) * 60 + int.parse(m.group(4)!);
    if (start % ExcelLayout.slotMinutes != 0 ||
        end != start + ExcelLayout.slotMinutes ||
        start < 0 ||
        end > 1440) {
      continue;
    }
    final index = start ~/ ExcelLayout.slotMinutes;
    if (!seen.add(index)) {
      issues.add(ImportIssue(ImportIssueCode.duplicateTimeRows, cell: c.ref));
      continue;
    }
    indexByRow[c.row] = index;
  }
  if (indexByRow.length < _minLabels) return null;

  final missing = ExcelLayout.rowsPerDay - seen.length;
  if (missing > 0) {
    issues.add(ImportIssue(ImportIssueCode.missingTimeRows,
        args: {'count': '$missing'}));
  }
  return _Grid(indexByRow, issues);
}

/// Which weekday each day column holds: by the header names (any of the four
/// languages), else by the order recorded in the file's properties. Null when
/// neither works.
Map<int, int>? _dayColumns(
  XlsxWorkbook wb,
  XlsxSheetData sheet,
  _Grid grid,
  List<ImportIssue> issues,
) {
  // The header is the row above the grid with the most weekday names.
  Map<int, int> best = {};
  for (var r = grid.minRow - 1; r >= 1 && r >= grid.minRow - 8; r--) {
    final found = <int, int>{};
    for (final c in sheet.cells.values) {
      if (c.row != r || c.col <= ExcelLayout.timeCol) continue;
      if (c.kind != XlsxCellKind.text && c.kind != XlsxCellKind.number) continue;
      final wd = weekdayFromLabel(normalizeCellText(c.text));
      if (wd != null) found[c.col] = wd;
    }
    if (found.length > best.length) best = found;
  }
  if (best.length == 7 && best.values.toSet().length == 7) return best;

  // Fallback: the template records its column order, e.g. "days=6712345".
  final m = _markerRe.firstMatch(wb.keywords ?? '');
  if (m != null) {
    final digits = m.group(1)!.split('').map(int.parse).toList();
    if (digits.toSet().length == 7) {
      issues.add(const ImportIssue(ImportIssueCode.headersFromMarker));
      return {
        for (var i = 0; i < 7; i++) ExcelLayout.firstDayCol + i: digits[i],
      };
    }
  }
  return null;
}

ExcelImportResult _readSheet(
  XlsxWorkbook wb,
  XlsxSheetData sheet,
  _Grid grid,
) {
  final issues = <ImportIssue>[...grid.issues];
  final dayCols = _dayColumns(wb, sheet, grid, issues);
  if (dayCols == null) {
    return const ExcelImportResult.failed(ImportFailure.weekdayColumns);
  }
  final reader = _SheetReader(wb, sheet, grid, dayCols, issues);
  reader.run();

  final colOrder = dayCols.keys.toList()..sort();
  final dayOrder = [for (final c in colOrder) dayCols[c]!];
  final dayRank = {for (var i = 0; i < dayOrder.length; i++) dayOrder[i]: i};
  final activities = reader.activities
    ..sort((a, b) {
      final d = dayRank[a.weekday]!.compareTo(dayRank[b.weekday]!);
      if (d != 0) return d;
      final s = a.startMin.compareTo(b.startMin);
      if (s != 0) return s;
      final e = a.endMin.compareTo(b.endMin);
      return e != 0 ? e : a.title.compareTo(b.title);
    });
  if (activities.isEmpty) {
    issues.add(const ImportIssue(ImportIssueCode.noActivities));
  }
  return ExcelImportResult(
    activities: List.unmodifiable(activities),
    issues: List.unmodifiable(issues),
    dayOrder: dayOrder,
  );
}

class _SheetReader {
  _SheetReader(this.wb, this.sheet, this.grid, this.dayCols, this.issues)
      : merges = sheet.merges.length > 5000
            ? sheet.merges.sublist(0, 5000)
            : sheet.merges;

  final XlsxWorkbook wb;
  final XlsxSheetData sheet;
  final _Grid grid;
  final Map<int, int> dayCols;
  final List<ImportIssue> issues;
  final List<XlsxRange> merges;
  final List<ImportedActivity> activities = [];

  XlsxRange? _mergeAt(int row, int col) {
    for (final m in merges) {
      if (!m.isSingleCell && m.contains(row, col)) return m;
    }
    return null;
  }

  void run() {
    final blocks = <XlsxRange>[];

    // Merged cells that sit on the day columns inside the grid.
    for (final m in merges) {
      if (m.isSingleCell) continue;
      if (m.row2 < grid.minRow || m.row1 > grid.maxRow) continue;
      final touchesDay = dayCols.keys.any((c) => c >= m.col1 && c <= m.col2);
      final touchesTime =
          m.col1 <= ExcelLayout.timeCol && m.col2 >= ExcelLayout.timeCol;
      if (touchesTime && touchesDay) {
        issues.add(ImportIssue(ImportIssueCode.mergeIncludesTimeColumn,
            cell: m.ref));
        continue;
      }
      if (touchesDay) blocks.add(m);
    }

    // Every other cell of the day columns.
    final cells = sheet.cells.values.toList()
      ..sort((a, b) => a.row != b.row ? a.row.compareTo(b.row) : a.col.compareTo(b.col));
    for (final c in cells) {
      if (!dayCols.containsKey(c.col)) continue;
      if (c.row < grid.minRow || c.row > grid.maxRow) continue;
      final m = _mergeAt(c.row, c.col);
      if (m != null) {
        final isAnchor = c.row == m.row1 && c.col == m.col1;
        final hasText =
            (c.kind == XlsxCellKind.text || c.kind == XlsxCellKind.number) &&
                normalizeCellText(c.text).trim().isNotEmpty;
        if (!isAnchor && hasText) {
          issues.add(ImportIssue(ImportIssueCode.hiddenTextInMerge, cell: c.ref));
        }
        continue;
      }
      blocks.add(XlsxRange(c.row, c.col, c.row, c.col));
    }

    blocks.sort((a, b) =>
        a.row1 != b.row1 ? a.row1.compareTo(b.row1) : a.col1.compareTo(b.col1));
    for (final b in blocks) {
      _block(b);
    }
  }

  void _block(XlsxRange range) {
    final ref = range.ref;
    final anchor = sheet.cell(range.row1, range.col1);

    // ---- what the cell holds
    var text = '';
    if (anchor != null) {
      switch (anchor.kind) {
        case XlsxCellKind.text:
        case XlsxCellKind.number:
          text = normalizeCellText(anchor.text).trim();
        case XlsxCellKind.dateTime:
          issues.add(ImportIssue(ImportIssueCode.dateOrTimeCell, cell: ref));
          return;
        case XlsxCellKind.error:
        case XlsxCellKind.boolean:
          issues.add(ImportIssue(ImportIssueCode.unreadableCell, cell: ref));
          return;
      }
    }

    // ---- its color (white = no custom color)
    final fill = wb.styles.fillOf(anchor?.style ?? 0);
    int? color = fill.argb;
    if (color == 0xFFFFFFFF) color = null;

    if (text.isEmpty) {
      // A colored cell with no name is not an activity: report it.
      if (color != null) {
        issues.add(ImportIssue(ImportIssueCode.missingName, cell: ref));
      }
      return;
    }
    if (fill.unsupported) {
      issues.add(ImportIssue(ImportIssueCode.unsupportedFill, cell: ref));
    }

    // ---- where it sits: the rows (inside the grid) and the day columns
    // Only the grid's own rows are looked at: a merge may be a whole column.
    final rows = <int>[
      for (var r = range.row1 < grid.minRow ? grid.minRow : range.row1;
          r <= (range.row2 > grid.maxRow ? grid.maxRow : range.row2);
          r++)
        if (grid.indexByRow.containsKey(r)) r,
    ];
    final cols = dayCols.keys
        .where((c) => c >= range.col1 && c <= range.col2)
        .toList()
      ..sort();
    if (rows.isEmpty || cols.isEmpty) {
      issues.add(ImportIssue(ImportIssueCode.unmappedRow, cell: ref));
      return;
    }
    final clippedRows = range.row1 < grid.minRow || range.row2 > grid.maxRow;
    final clippedCols = range.col1 < dayCols.keys.reduce((a, b) => a < b ? a : b) ||
        range.col2 > dayCols.keys.reduce((a, b) => a > b ? a : b);
    if (clippedRows || clippedCols) {
      issues.add(
          ImportIssue(ImportIssueCode.mergeExtendsOutsideGrid, cell: ref));
    }
    if (cols.length > 1) {
      issues.add(ImportIssue(ImportIssueCode.mergeAcrossDays, cell: ref));
    }
    // The position gives the time when nothing is written: first row's start
    // to the last row's end (one row = 30 minutes).
    final spanStart = grid.indexByRow[rows.first]! * ExcelLayout.slotMinutes;
    final spanEnd = (grid.indexByRow[rows.last]! + 1) * ExcelLayout.slotMinutes;

    // ---- the activities in the text
    final segments = splitActivities(text);
    if (!segments.any((s) => s.hasRange) && hasLooseTime(text)) {
      issues.add(ImportIssue(ImportIssueCode.timeWithoutRange,
          cell: ref, args: {'text': text}));
    }
    for (final seg in segments) {
      if (seg.problem != null) {
        issues.add(ImportIssue(ImportIssueCode.invalidTime, cell: ref, args: {
          'text': seg.rangeText,
          'reason': seg.problem!.name,
        }));
        continue;
      }
      if (seg.title.isEmpty) {
        issues.add(ImportIssue(ImportIssueCode.missingName, cell: ref));
        continue;
      }
      final explicit = seg.range != null;
      final start = explicit ? seg.range!.start : spanStart;
      final end = explicit ? seg.range!.end : spanEnd;
      if (explicit) {
        // The written time wins. It is only reported when it is far from the
        // cell, which usually means a typo.
        final gap = start >= spanEnd
            ? start - spanEnd
            : (end <= spanStart ? spanStart - end : 0);
        if (gap > _farMinutes) {
          issues.add(ImportIssue(ImportIssueCode.timeOutsideCell,
              cell: ref, args: {'text': seg.rangeText}));
        }
      }
      for (final c in cols) {
        activities.add(ImportedActivity(
          title: seg.title,
          weekday: dayCols[c]!,
          startMin: start,
          endMin: end,
          colorArgb: color,
          explicitTime: explicit,
          cell: ref,
        ));
      }
    }
  }
}
