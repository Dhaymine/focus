import 'timetable_models.dart';

/// The fixed geometry of the Excel timetable. The template generator, the
/// exporter and the importer all read it from here, so a file written by one
/// is always understood by another.
///
/// Rows and columns are 1-based, as in Excel.
///
///   row 1   title
///   row 2   hint
///   row 3   header: "Time" + the seven weekday names
///   rows 4-51  48 half-hour rows, 00:00-00:30 ... 23:30-24:00
///   column A   time labels,  columns B-H   the seven days
class ExcelLayout {
  const ExcelLayout._();

  static const int slotMinutes = 30;
  static const int rowsPerDay = 48;
  static const int dayCount = 7;

  static const int titleRow = 1;
  static const int hintRow = 2;
  static const int headerRow = 3;
  static const int firstGridRow = 4;
  static const int lastGridRow = firstGridRow + rowsPerDay - 1; // 51
  static const int notesFirstRow = lastGridRow + 2; // 53

  static const int timeCol = 1; // A
  static const int firstDayCol = 2; // B
  static const int lastDayCol = firstDayCol + dayCount - 1; // H

  /// 17 pt per 30 minutes = 34 pt per hour. 48 rows = 816 pt, the same height
  /// as 24 hourly rows of 34 pt.
  static const double rowHeightPt = 17;
  static const double headerHeightPt = 24;
  static const double titleHeightPt = 28;
  static const double hintHeightPt = 20;
  static const double timeColWidth = 14;
  static const double dayColWidth = 22;

  /// Time-column colors. They exist only in column A, never in the day
  /// columns, so the importer can never take them for an activity color.
  static const int fullHourFillArgb = 0xFFB4C7E7;
  static const int halfHourFillArgb = 0xFFE7EEF8;

  /// Row index 0..47 of the half-hour that starts at [minute].
  static int gridIndexOfMinute(int minute) => minute ~/ slotMinutes;

  /// Excel row (1-based) of grid index [i] (0..47).
  static int excelRowOfIndex(int i) => firstGridRow + i;

  /// Grid index (0..47) of Excel row [row], or null outside the grid.
  static int? indexOfExcelRow(int row) {
    final i = row - firstGridRow;
    return (i >= 0 && i < rowsPerDay) ? i : null;
  }

  /// "08:00–08:30" for grid index 8; the last row is "23:30–24:00".
  static String timeLabel(int i) =>
      '${fmtMin(i * slotMinutes)}\u2013${fmtMin((i + 1) * slotMinutes)}';

  /// Rows that start a full hour (00:00, 01:00, ...).
  static bool isFullHour(int i) => i.isEven;

  /// Column letter(s) of a 1-based column number: 1 -> A, 8 -> H.
  static String colLetter(int col) {
    var n = col;
    final b = StringBuffer();
    while (n > 0) {
      final r = (n - 1) % 26;
      b.write(String.fromCharCode(65 + r));
      n = (n - 1) ~/ 26;
    }
    return b.toString().split('').reversed.join();
  }

  /// "B4" for row 4, column 2.
  static String cellRef(int row, int col) => '${colLetter(col)}$row';
}
