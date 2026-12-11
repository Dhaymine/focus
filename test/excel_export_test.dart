import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/timetable/data/excel_template_builder.dart';
import 'package:focus/features/timetable/data/excel_timetable_parser.dart';
import 'package:focus/features/timetable/data/xlsx/xlsx_reader.dart';
import 'package:focus/features/timetable/domain/excel_export_plan.dart';
import 'package:focus/features/timetable/domain/excel_import_models.dart';
import 'package:focus/features/timetable/domain/excel_layout.dart';

const _texts = ExcelTemplateTexts(
  sheetName: 'Timetable',
  title: 'Weekly timetable',
  hint: 'Fill in your activities.',
  timeHeader: 'Time',
  notes: ['Note one', 'Note two'],
);

const int _red = 0xFFEF4444;
const int _green = 0xFF22C55E;
const int _blue = 0xFF3D8BFF;
const int _pink = 0xFFEC4899;
const int _amber = 0xFFF59E0B;

ExportActivity _a(String title, int weekday, int start, int end, int color) =>
    ExportActivity(
      title: title,
      weekday: weekday,
      startMin: start,
      endMin: end,
      colorArgb: color,
    );

int _m(int h, int m) => h * 60 + m;

TimetableExport _export(List<ExportActivity> acts, {String lang = 'en'}) =>
    buildTimetableExport(languageCode: lang, texts: _texts, activities: acts);

/// What the importer makes of an exported file, as comparable strings.
List<String> _read(ExcelImportResult r) => [
      for (final a in r.activities)
        '${a.weekday}|${a.title}|${a.startMin}-${a.endMin}|'
            '${a.colorArgb?.toRadixString(16)}',
    ]..sort();

List<String> _expect(List<ExportActivity> acts) => [
      for (final a in acts)
        '${a.weekday}|${a.title}|${a.startMin}-${a.endMin}|'
            '${a.colorArgb.toRadixString(16)}',
    ]..sort();

void main() {
  group('round trip through the importer', () {
    final acts = [
      // The specification's own example, Monday.
      _a('Mathematics', 1, _m(8, 0), _m(10, 0), _red),
      _a('Physics', 1, _m(10, 0), _m(11, 30), _green),
      _a('Programming', 1, _m(14, 0), _m(15, 0), _blue),
      // Not on a 30-minute boundary, two activities in one half hour.
      _a('Maths', 2, _m(8, 0), _m(10, 20), _red),
      _a('Physics', 2, _m(10, 25), _m(11, 30), _pink),
      _a('Math', 3, _m(8, 0), _m(8, 20), _amber),
      _a('Reading', 3, _m(8, 20), _m(8, 30), _blue),
      // Midnight end, early start, a short one.
      _a('Night study', 7, _m(22, 0), 1440, _green),
      _a('Run', 5, 0, _m(0, 30), _red),
      _a('Coffee', 4, _m(9, 10), _m(9, 25), _pink),
    ];

    test('every name, day, exact time and color comes back', () {
      final out = _export(acts);
      expect(out.plan.skipped, isEmpty);
      final back = parseExcelTimetable(out.bytes);
      expect(back.ok, isTrue);
      expect(_read(back), _expect(acts));
    });

    test('exporting what was imported changes nothing', () {
      final first = parseExcelTimetable(_export(acts).bytes);
      final again = _export([
        for (final i in first.activities)
          _a(i.title, i.weekday, i.startMin, i.endMin, i.colorArgb!),
      ]);
      expect(_read(parseExcelTimetable(again.bytes)), _expect(acts));
    });

    test('works in Arabic (Saturday-first week) and every language', () {
      for (final lang in ['en', 'fr', 'ar', 'es']) {
        final back = parseExcelTimetable(_export(acts, lang: lang).bytes);
        expect(_read(back), _expect(acts), reason: lang);
      }
      final ar = parseExcelTimetable(_export(acts, lang: 'ar').bytes);
      expect(ar.dayOrder, [6, 7, 1, 2, 3, 4, 5]);
    });

    test('a true overlap (two activities at the same time) is kept', () {
      final over = [
        _a('Lecture', 1, _m(9, 0), _m(11, 0), _red),
        _a('Lab', 1, _m(10, 0), _m(12, 0), _blue),
      ];
      final out = _export(over);
      expect(out.plan.skipped, isEmpty);
      expect(_read(parseExcelTimetable(out.bytes)), _expect(over));
    });

    test('an empty week gives a valid file with no activities', () {
      final back = parseExcelTimetable(_export(const []).bytes);
      expect(back.ok, isTrue);
      expect(back.activities, isEmpty);
    });
  });

  group('what the file looks like', () {
    test('an activity is one merged block with its own fill', () {
      final out = _export([_a('Maths', 1, _m(8, 0), _m(10, 0), _red)]);
      final wb = XlsxWorkbook.open(out.bytes);
      final sheet = wb.sheet(0);
      // English week starts on Monday: column B. 08:00 is grid row 16.
      final row = ExcelLayout.excelRowOfIndex(16);
      expect(sheet.merges.map((m) => m.ref),
          contains('B$row:B${row + 3}'));
      final cell = sheet.cell(row, ExcelLayout.firstDayCol)!;
      expect(wb.styles.fillOf(cell.style).argb, _red);
      // Aligned: the position says it all, so only the name is written.
      expect(cell.text, 'Maths');
    });

    test('an unaligned time is written in the cell, never rounded', () {
      final out = _export([_a('Maths', 1, _m(8, 0), _m(10, 20), _red)]);
      final sheet = XlsxWorkbook.open(out.bytes).sheet(0);
      final row = ExcelLayout.excelRowOfIndex(16);
      expect(sheet.cell(row, ExcelLayout.firstDayCol)!.text,
          'Maths 08:00\u201310:20');
    });

    test('an end at midnight is written as 24:00', () {
      final out = _export([_a('Late', 1, _m(23, 10), 1440, _red)]);
      final sheet = XlsxWorkbook.open(out.bytes).sheet(0);
      final row = ExcelLayout.excelRowOfIndex(46);
      expect(sheet.cell(row, ExcelLayout.firstDayCol)!.text,
          'Late 23:10\u201324:00');
    });

    test('time column colors are untouched and never read as activities', () {
      final out = _export([_a('Maths', 1, _m(8, 0), _m(9, 0), _red)]);
      final wb = XlsxWorkbook.open(out.bytes);
      final sheet = wb.sheet(0);
      for (var i = 0; i < 48; i++) {
        final c = sheet.cell(ExcelLayout.excelRowOfIndex(i), 1)!;
        expect(
          wb.styles.fillOf(c.style).argb,
          ExcelLayout.isFullHour(i)
              ? ExcelLayout.fullHourFillArgb
              : ExcelLayout.halfHourFillArgb,
          reason: 'row $i',
        );
      }
      expect(parseExcelTimetable(out.bytes).activities.length, 1);
    });

    test('same size as the template: 48 rows, no extra rows in the grid', () {
      final tpl = XlsxWorkbook.open(buildTimetableTemplate(
              languageCode: 'en', texts: _texts))
          .sheet(0);
      final exp = XlsxWorkbook.open(
              _export([_a('Maths', 1, _m(8, 0), _m(9, 0), _red)]).bytes)
          .sheet(0);
      for (var r = ExcelLayout.firstGridRow; r <= ExcelLayout.lastGridRow; r++) {
        expect(exp.cell(r, 1)!.text, tpl.cell(r, 1)!.text);
      }
    });
  });

  group('sharing a half hour', () {
    test('both activities get their own cell, and the moved one says its time',
        () {
      final plan = planExport([
        _a('Math', 1, _m(8, 0), _m(8, 20), _amber),
        _a('Reading', 1, _m(8, 20), _m(8, 30), _blue),
      ], const [1, 2, 3, 4, 5, 6, 7]);
      expect(plan.placed.length, 2);
      expect(plan.skipped, isEmpty);
      expect(plan.moved, 1);
      final rows = plan.placed.map((p) => p.firstRow).toSet();
      expect(rows.length, 2, reason: 'different cells');
      expect(plan.placed.every((p) => p.writeRange), isTrue);
    });

    test('an aligned activity keeps its own rows over a later overlapping one',
        () {
      final plan = planExport([
        _a('Long', 1, _m(9, 0), _m(11, 0), _red),
        _a('Short', 1, _m(10, 0), _m(10, 30), _blue),
      ], const [1, 2, 3, 4, 5, 6, 7]);
      final long = plan.placed.firstWhere((p) => p.activity.title == 'Long');
      expect(long.firstRow, 18);
      expect(long.rowCount, 4);
      expect(long.writeRange, isFalse);
    });

    test('a day with every row taken reports what it could not place', () {
      final acts = [
        for (var i = 0; i < 48; i++)
          _a('Block $i', 1, i * 30, (i + 1) * 30, _red),
        _a('One more', 1, _m(9, 0), _m(9, 30), _blue),
      ];
      final out = _export(acts);
      expect(out.plan.skipped.map((a) => a.title).toList(), ['One more']);
      expect(out.exportedCount, 48);
    });

    test('an unusable activity is reported, not dropped silently', () {
      final out = _export([
        _a('', 1, _m(8, 0), _m(9, 0), _red),
        _a('Backwards', 1, _m(9, 0), _m(8, 0), _red),
      ]);
      expect(out.plan.skipped.length, 2);
      expect(out.exportedCount, 0);
    });
  });

  group('titles', () {
    test('a title that looks like a time is not read back as one', () {
      final out = _export([_a('Bus 8:15-8:45 line', 1, _m(9, 0), _m(10, 0), _red)]);
      final back = parseExcelTimetable(out.bytes);
      expect(back.activities.length, 1);
      expect(back.activities.single.startMin, _m(9, 0));
      expect(back.activities.single.endMin, _m(10, 0));
      expect(back.activities.single.title, contains('Bus'));
    });

    test('Arabic, accents, ampersands and quotes survive', () {
      final acts = [
        _a('رياضيات', 1, _m(8, 0), _m(9, 0), _red),
        _a('Français & "maths" <1>', 2, _m(10, 0), _m(11, 0), _green),
      ];
      final back = parseExcelTimetable(_export(acts).bytes);
      expect(_read(back), _expect(acts));
    });
  });
}
