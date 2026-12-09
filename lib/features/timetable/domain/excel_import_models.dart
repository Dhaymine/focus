/// What reading an Excel timetable produces. These types carry no text for the
/// user: each problem is a code plus arguments, and the preview screen turns
/// codes into localized sentences. Nothing here depends on Flutter or on the
/// Excel file format.
library;

/// How serious a reported problem is.
enum ImportSeverity {
  /// Worth knowing, nothing was lost.
  info,

  /// Imported, but not exactly as written (or something was set aside).
  warning,

  /// Content that could not be read was skipped.
  error,
}

enum ImportIssueCode {
  // ---- structure of the sheet
  /// Some of the 48 time labels in column A are missing.
  missingTimeRows,

  /// A time label appears twice; the first one is used.
  duplicateTimeRows,

  /// A cell sits in a row that has no time label.
  unmappedRow,

  /// The weekday headers were not recognized; the column order recorded in
  /// the file's properties was used.
  headersFromMarker,

  // ---- merged cells
  /// One merged cell covers several days: it is imported once for each day.
  mergeAcrossDays,

  /// The merged cell reaches past the grid: only the part inside is used.
  mergeExtendsOutsideGrid,

  /// A merged cell also holds the time column: its content was skipped.
  mergeIncludesTimeColumn,

  /// Text sits in a cell hidden under a merge: it is not imported.
  hiddenTextInMerge,

  // ---- cell content
  /// An error value (#REF!) or a boolean: skipped.
  unreadableCell,

  /// A date or time value instead of text: skipped.
  dateOrTimeCell,

  /// A colored or time-only cell without an activity name: skipped.
  missingName,

  /// A written time range that is not valid (see the `reason` argument).
  invalidTime,

  /// A time such as "18:00" without an end: not used as a time.
  timeWithoutRange,

  /// The written time does not touch the rows the cell covers.
  timeOutsideCell,

  /// The fill is not a plain color (pattern, gradient): imported without color.
  unsupportedFill,

  /// The sheet is valid but holds no activity.
  noActivities,
}

extension ImportIssueCodeInfo on ImportIssueCode {
  ImportSeverity get severity {
    switch (this) {
      case ImportIssueCode.invalidTime:
      case ImportIssueCode.mergeIncludesTimeColumn:
      case ImportIssueCode.unreadableCell:
      case ImportIssueCode.dateOrTimeCell:
        return ImportSeverity.error;
      case ImportIssueCode.headersFromMarker:
      case ImportIssueCode.timeOutsideCell:
        return ImportSeverity.info;
      case ImportIssueCode.missingTimeRows:
      case ImportIssueCode.duplicateTimeRows:
      case ImportIssueCode.unmappedRow:
      case ImportIssueCode.mergeAcrossDays:
      case ImportIssueCode.mergeExtendsOutsideGrid:
      case ImportIssueCode.hiddenTextInMerge:
      case ImportIssueCode.missingName:
      case ImportIssueCode.timeWithoutRange:
      case ImportIssueCode.unsupportedFill:
      case ImportIssueCode.noActivities:
        return ImportSeverity.warning;
    }
  }
}

/// One thing the user should know about, tied to a cell when there is one.
class ImportIssue {
  const ImportIssue(this.code, {this.cell, this.args = const {}});

  final ImportIssueCode code;

  /// "B20" or "B20:B23" (the merged range); null for whole-sheet problems.
  final String? cell;

  /// Values for the message: `text`, `reason`, `count`, ...
  final Map<String, String> args;

  ImportSeverity get severity => code.severity;

  @override
  String toString() => 'ImportIssue(${code.name}${cell == null ? '' : ' @$cell'}'
      '${args.isEmpty ? '' : ' $args'})';
}

/// One activity read from the sheet.
class ImportedActivity {
  const ImportedActivity({
    required this.title,
    required this.weekday,
    required this.startMin,
    required this.endMin,
    required this.colorArgb,
    required this.explicitTime,
    required this.cell,
  });

  final String title;

  /// DateTime.weekday: 1 = Monday ... 7 = Sunday.
  final int weekday;

  /// Minutes after midnight; [endMin] may be 1440 (24:00).
  final int startMin;
  final int endMin;

  /// The cell's own background color as 0xFFRRGGBB, or null when the cell has
  /// none (or white): the app then uses its automatic color.
  final int? colorArgb;

  /// True when the time was written in the cell, false when it was inferred
  /// from the cell's position.
  final bool explicitTime;

  /// Where it came from, for messages: "B20" or "B20:B23".
  final String cell;

  int get durationMin => endMin - startMin;

  @override
  String toString() => 'ImportedActivity($title wd$weekday '
      '$startMin-$endMin ${colorArgb?.toRadixString(16)} $cell)';
}

/// Why a file could not be read at all.
enum ImportFailure {
  /// Not a spreadsheet file (a CSV, an image, an empty file...).
  notAnXlsx,

  /// A spreadsheet, but not an .xlsx: old .xls, a password-protected file,
  /// or OpenDocument (.ods).
  unsupportedFormat,

  /// A damaged or truncated file.
  corruptFile,

  /// Unreasonably large.
  tooLarge,

  /// A valid workbook without the template's time rows.
  notATimetable,

  /// The weekday columns could not be identified.
  weekdayColumns,
}

class ExcelImportResult {
  const ExcelImportResult({
    this.activities = const [],
    this.issues = const [],
    this.failure,
    this.dayOrder = const [],
  });

  const ExcelImportResult.failed(this.failure)
      : activities = const [],
        issues = const [],
        dayOrder = const [];

  /// Sorted by day (in the sheet's column order), then start time.
  final List<ImportedActivity> activities;
  final List<ImportIssue> issues;

  /// Non-null when nothing could be read; then [activities] is empty.
  final ImportFailure? failure;

  /// The weekdays in the sheet's column order (e.g. 6,7,1,2,3,4,5).
  final List<int> dayOrder;

  bool get ok => failure == null;

  Iterable<ImportIssue> issuesOf(ImportSeverity s) =>
      issues.where((i) => i.severity == s);
}
