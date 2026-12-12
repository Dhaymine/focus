import 'dart:math' as math;
import 'dart:typed_data';

import '../domain/excel_export_plan.dart';
import '../domain/excel_layout.dart';
import '../domain/timetable_models.dart';
import '../domain/weekday_names.dart';
import 'xlsx/xlsx_writer.dart';

/// The words in the template that are not weekday names. They come from the
/// app's localized strings; this layer stays free of Flutter.
class ExcelTemplateTexts {
  const ExcelTemplateTexts({
    required this.sheetName,
    required this.title,
    required this.hint,
    required this.timeHeader,
    required this.notes,
  });

  final String sheetName;
  final String title;
  final String hint;
  final String timeHeader;

  /// Short "how to fill" lines written BELOW the grid (never inside it).
  final List<String> notes;
}

/// Written to the file's keywords. If a header was edited beyond recognition,
/// the importer can still recover the column order from here.
///
/// The seven weekdays are ONE string of digits (Saturday-first = `6712345`),
/// with no commas or spaces: LibreOffice treats the keywords field as a list
/// and rewrites separators when the user saves the file, which would break
/// `6,7,1,2,3,4,5`. The importer must read `days=([1-7]{7})` and tolerate any
/// whitespace around the tokens.
String templateMarker(List<int> dayOrder) =>
    'FOCUS-TIMETABLE-V1 days=${dayOrder.join()} slot=${ExcelLayout.slotMinutes}';

const XlsxEdge _gridEdge = XlsxEdge('thin', 0xFFA6A6A6);
const XlsxEdge _hourEdge = XlsxEdge('thin', 0xFF595959);

/// Generates the EMPTY weekly timetable: a time column plus seven weekday
/// columns in the app's own week order (Saturday first for Arabic, Monday
/// first otherwise), and 48 half-hour rows from 00:00 to 24:00.
///
/// No activities are written. Time-column colors never appear in the day
/// columns, so they cannot be mistaken for activity colors.
Uint8List buildTimetableTemplate({
  required String languageCode,
  String? countryCode,
  required ExcelTemplateTexts texts,
  DateTime? now,
}) => _buildWorkbook(
  languageCode: languageCode,
  countryCode: countryCode,
  texts: texts,
  plan: const ExportPlan([], [], 0),
  now: now,
);

/// The result of exporting a week.
class TimetableExport {
  const TimetableExport(this.bytes, this.plan);

  final Uint8List bytes;

  /// Where each activity went; [ExportPlan.skipped] lists any that could not
  /// be written (it is empty in practice).
  final ExportPlan plan;

  int get exportedCount => plan.placed.length;
}

/// The same workbook as the template (same layout, header colors and notes)
/// with the given [activities] written into it, so the file can be edited in
/// a spreadsheet program and imported again.
///
/// Each activity becomes one block in its weekday column: merged over the
/// rows it covers and filled with its own color. The time column keeps its
/// own colors and is never touched. Activities that are not on a 30-minute
/// boundary, or that share a half hour with another, carry their exact time
/// range in the cell, which the importer treats as authoritative.
TimetableExport buildTimetableExport({
  required String languageCode,
  String? countryCode,
  required ExcelTemplateTexts texts,
  required List<ExportActivity> activities,
  DateTime? now,
}) {
  final order = weekdayOrder(
    weekStartWeekdayFor(languageCode, countryCode: countryCode),
  );
  final plan = planExport(activities, order);
  return TimetableExport(
    _buildWorkbook(
      languageCode: languageCode,
      countryCode: countryCode,
      texts: texts,
      plan: plan,
      now: now,
    ),
    plan,
  );
}

/// Black or white text, whichever reads better on [fillArgb] (same threshold
/// as the app's own `onSlotColor`).
int _textOn(int fillArgb) {
  double lin(int c) {
    final v = c / 255;
    return v <= 0.03928
        ? v / 12.92
        : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  }

  final l =
      0.2126 * lin((fillArgb >> 16) & 0xFF) +
      0.7152 * lin((fillArgb >> 8) & 0xFF) +
      0.0722 * lin(fillArgb & 0xFF);
  return l > 0.30 ? 0xFF1B1B1F : 0xFFFFFFFF;
}

Uint8List _buildWorkbook({
  required String languageCode,
  String? countryCode,
  required ExcelTemplateTexts texts,
  required ExportPlan plan,
  DateTime? now,
}) {
  final order = weekdayOrder(
    weekStartWeekdayFor(languageCode, countryCode: countryCode),
  );
  final names = weekdayLabels(languageCode);
  final rtl = languageCode == 'ar';
  final textAlign = rtl ? 'right' : 'left';

  final sheet = XlsxSheet(texts.sheetName)
    ..freezeRows = ExcelLayout.headerRow
    ..freezeCols = ExcelLayout.timeCol
    ..showGridLines = false
    ..fitToPage = true;

  sheet.colWidths[ExcelLayout.timeCol] = ExcelLayout.timeColWidth;
  for (var c = ExcelLayout.firstDayCol; c <= ExcelLayout.lastDayCol; c++) {
    sheet.colWidths[c] = ExcelLayout.dayColWidth;
  }

  // Row 1: title, row 2: hint (merged across the table's width).
  final titleStyle = XlsxStyle(
    bold: true,
    fontSize: 16,
    fontArgb: 0xFF1F3864,
    horizontal: textAlign,
    rtl: rtl,
  );
  final hintStyle = XlsxStyle(
    italic: true,
    fontSize: 10,
    fontArgb: 0xFF595959,
    horizontal: textAlign,
    wrap: true,
    rtl: rtl,
  );
  _banner(
    sheet,
    ExcelLayout.titleRow,
    texts.title,
    titleStyle,
    ExcelLayout.titleHeightPt,
  );
  _banner(
    sheet,
    ExcelLayout.hintRow,
    texts.hint,
    hintStyle,
    ExcelLayout.hintHeightPt,
  );

  // Row 3: header.
  const headerStyle = XlsxStyle(
    bold: true,
    fontArgb: 0xFFFFFFFF,
    fillArgb: 0xFF2F5597,
    left: _gridEdge,
    right: _gridEdge,
    top: _gridEdge,
    bottom: _gridEdge,
  );
  sheet.rowHeights[ExcelLayout.headerRow] = ExcelLayout.headerHeightPt;
  sheet.put(
    ExcelLayout.headerRow,
    ExcelLayout.timeCol,
    XlsxCell(text: texts.timeHeader, style: headerStyle),
  );
  for (var i = 0; i < ExcelLayout.dayCount; i++) {
    sheet.put(
      ExcelLayout.headerRow,
      ExcelLayout.firstDayCol + i,
      XlsxCell(text: names[order[i] - 1], style: headerStyle),
    );
  }

  // Rows 4-51: 48 half-hour rows.
  for (var i = 0; i < ExcelLayout.rowsPerDay; i++) {
    final row = ExcelLayout.excelRowOfIndex(i);
    final full = ExcelLayout.isFullHour(i);
    // A darker line marks each full hour: above a full-hour row, below the
    // half-hour row before it (and below the last row).
    final top = full ? _hourEdge : _gridEdge;
    final bottom = full ? _gridEdge : _hourEdge;

    sheet.rowHeights[row] = ExcelLayout.rowHeightPt;
    sheet.put(
      row,
      ExcelLayout.timeCol,
      XlsxCell(
        text: ExcelLayout.timeLabel(i),
        style: XlsxStyle(
          bold: full,
          fontSize: 10,
          fillArgb: full
              ? ExcelLayout.fullHourFillArgb
              : ExcelLayout.halfHourFillArgb,
          textFormat: true,
          left: _gridEdge,
          right: _gridEdge,
          top: top,
          bottom: bottom,
        ),
      ),
    );

    // Empty day cells: no text, no fill, formatted as Text so "08:00-10:20"
    // stays exactly as typed.
    final dayStyle = XlsxStyle(
      fontSize: 10,
      wrap: true,
      textFormat: true,
      left: _gridEdge,
      right: _gridEdge,
      top: top,
      bottom: bottom,
    );
    for (var d = 0; d < ExcelLayout.dayCount; d++) {
      sheet.put(row, ExcelLayout.firstDayCol + d, XlsxCell(style: dayStyle));
    }
  }

  // Activities: one block per placement, over the empty day cells above.
  for (final p in plan.placed) {
    final a = p.activity;
    final col = ExcelLayout.firstDayCol + p.dayIndex;
    final fill = a.colorArgb | 0xFF000000;
    for (var i = p.firstRow; i <= p.lastRow; i++) {
      final first = i == p.firstRow;
      final last = i == p.lastRow;
      // Keep the grid lines: the block's outer edges are the grid edges,
      // the inner ones are hidden by the merge.
      final style = XlsxStyle(
        fontSize: 10,
        fontArgb: _textOn(fill),
        fillArgb: fill,
        wrap: true,
        textFormat: true,
        rtl: rtl,
        vertical: p.rowCount > 1 ? 'top' : 'center',
        left: _gridEdge,
        right: _gridEdge,
        top: first ? (ExcelLayout.isFullHour(i) ? _hourEdge : _gridEdge) : null,
        bottom: last
            ? (ExcelLayout.isFullHour(i) ? _gridEdge : _hourEdge)
            : null,
      );
      sheet.put(
        ExcelLayout.excelRowOfIndex(i),
        col,
        XlsxCell(text: first ? exportCellText(p) : null, style: style),
      );
    }
    if (p.rowCount > 1) {
      sheet.merges.add(
        '${ExcelLayout.cellRef(ExcelLayout.excelRowOfIndex(p.firstRow), col)}:'
        '${ExcelLayout.cellRef(ExcelLayout.excelRowOfIndex(p.lastRow), col)}',
      );
    }
  }

  // Notes below the grid. The importer ignores everything after row 51.
  final noteStyle = XlsxStyle(
    fontSize: 9,
    fontArgb: 0xFF404040,
    horizontal: textAlign,
    wrap: true,
    rtl: rtl,
  );
  for (var n = 0; n < texts.notes.length; n++) {
    _banner(
      sheet,
      ExcelLayout.notesFirstRow + n,
      texts.notes[n],
      noteStyle,
      26,
    );
  }

  return buildXlsx(
    sheet,
    XlsxProperties(
      title: texts.title,
      created: now ?? DateTime.now(),
      keywords: templateMarker(order),
    ),
  );
}

/// One merged row across A..H holding a single text.
void _banner(
  XlsxSheet sheet,
  int row,
  String text,
  XlsxStyle style,
  double height,
) {
  sheet.rowHeights[row] = height;
  sheet.put(row, ExcelLayout.timeCol, XlsxCell(text: text, style: style));
  for (var c = ExcelLayout.firstDayCol; c <= ExcelLayout.lastDayCol; c++) {
    sheet.put(row, c, XlsxCell(style: style));
  }
  sheet.merges.add(
    '${ExcelLayout.cellRef(row, ExcelLayout.timeCol)}:'
    '${ExcelLayout.cellRef(row, ExcelLayout.lastDayCol)}',
  );
}
