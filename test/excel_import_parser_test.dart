import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/timetable/data/excel_template_builder.dart';
import 'package:focus/features/timetable/data/excel_timetable_parser.dart';
import 'package:focus/features/timetable/data/xlsx/xlsx_writer.dart';
import 'package:focus/features/timetable/domain/excel_import_models.dart';
import 'package:focus/features/timetable/domain/excel_layout.dart';
import 'package:focus/features/timetable/domain/timetable_models.dart';
import 'package:focus/features/timetable/domain/weekday_names.dart';

const String _dir = 'test/fixtures/excel';

Uint8List _fixture(String file) => File('$_dir/$file').readAsBytesSync();

Map<String, dynamic> _expected(String name) =>
    jsonDecode(File('$_dir/$name.expected.json').readAsStringSync())
        as Map<String, dynamic>;

bool _close(int? a, int? b, int tol) {
  if (a == null || b == null) return a == b;
  for (final shift in [16, 8, 0]) {
    if (((a >> shift) & 0xFF) - ((b >> shift) & 0xFF) > tol ||
        ((b >> shift) & 0xFF) - ((a >> shift) & 0xFF) > tol) {
      return false;
    }
  }
  return true;
}

String _hex(int? c) => c == null ? 'none' : '0x${c.toRadixString(16)}';

int _byKey(ImportedActivity a, ImportedActivity b) {
  final d = a.weekday.compareTo(b.weekday);
  if (d != 0) return d;
  final s = a.startMin.compareTo(b.startMin);
  if (s != 0) return s;
  final e = a.endMin.compareTo(b.endMin);
  return e != 0 ? e : a.title.compareTo(b.title);
}

/// Parses the fixture and compares it with what was put into it: every
/// activity (title, day, start, end, color, explicit time, source cell) and
/// the set of reported problems. Theme colors may differ by one unit in a
/// channel (rounding); everything else must be exact.
void _expectFixture(String name, {String ext = 'xlsx', int colorTolerance = 0}) {
  final exp = _expected(name);
  final res = parseExcelTimetable(_fixture('$name.$ext'));
  expect(res.failure, isNull, reason: '$name failed: ${res.failure}');

  final want = [
    for (final a in exp['activities'] as List) a as Map<String, dynamic>,
  ];
  final got = [...res.activities]..sort(_byKey);
  want.sort((a, b) {
    final d = (a['weekday'] as int).compareTo(b['weekday'] as int);
    if (d != 0) return d;
    final s = (a['start'] as int).compareTo(b['start'] as int);
    if (s != 0) return s;
    final e = (a['end'] as int).compareTo(b['end'] as int);
    return e != 0 ? e : (a['title'] as String).compareTo(b['title'] as String);
  });

  expect(got.length, want.length,
      reason: '$name: ${got.length} activities, expected ${want.length}\n'
          'got: $got\nissues: ${res.issues}');
  for (var i = 0; i < want.length; i++) {
    final w = want[i];
    final g = got[i];
    final label = '$name: ${w['title']}';
    expect(g.title, w['title'], reason: label);
    expect(g.weekday, w['weekday'], reason: '$label weekday');
    expect(g.startMin, w['start'], reason: '$label start');
    expect(g.endMin, w['end'], reason: '$label end');
    expect(g.explicitTime, w['explicit'], reason: '$label explicit');
    if (w.containsKey('cell')) expect(g.cell, w['cell'], reason: '$label cell');
    expect(_close(g.colorArgb, w['color'] as int?, colorTolerance), isTrue,
        reason: '$label color ${_hex(g.colorArgb)} != ${_hex(w['color'] as int?)}');
  }

  // Problems: compared as a set of "code" or "code@cell" (the cell is compared
  // for the codes whose expectation names one).
  final wantIssues = [for (final i in exp['issues'] as List) i as Map<String, dynamic>];
  final codesWithCell = {
    for (final i in wantIssues)
      if (i['cell'] != null) i['code'] as String,
  };
  final wantKeys = [
    for (final i in wantIssues)
      i['cell'] != null ? '${i['code']}@${i['cell']}' : '${i['code']}',
  ]..sort();
  final gotKeys = [
    for (final i in res.issues)
      codesWithCell.contains(i.code.name) ? '${i.code.name}@${i.cell}' : i.code.name,
  ]..sort();
  expect(gotKeys, wantKeys, reason: '$name issues');
}

// ---- files made with the app's own writer ---------------------------------

({int row, int col}) _pos(String ref) {
  final m = RegExp(r'^([A-Z]+)(\d+)$').firstMatch(ref)!;
  var col = 0;
  for (final c in m.group(1)!.codeUnits) {
    col = col * 26 + (c - 64);
  }
  return (row: int.parse(m.group(2)!), col: col);
}

/// A timetable laid out like the app's template, with chosen cells filled in.
Uint8List _workbook({
  String lang = 'en',
  Map<String, ({String? text, int? fill})> cells = const {},
  List<String> merges = const [],
  bool unreadableHeaders = false,
  bool withMarker = true,
}) {
  final order = weekdayOrder(weekStartWeekdayFor(lang));
  final names = weekdayLabels(lang);
  const plain = XlsxStyle();
  final sheet = XlsxSheet('Timetable');
  sheet.put(3, 1, const XlsxCell(text: 'Time', style: plain));
  for (var i = 0; i < 7; i++) {
    sheet.put(
      3,
      2 + i,
      XlsxCell(
        text: unreadableHeaders ? 'col${i + 1}' : names[order[i] - 1],
        style: plain,
      ),
    );
  }
  for (var i = 0; i < 48; i++) {
    sheet.put(4 + i, 1, XlsxCell(text: ExcelLayout.timeLabel(i), style: plain));
  }
  cells.forEach((ref, c) {
    final p = _pos(ref);
    sheet.put(
      p.row,
      p.col,
      XlsxCell(text: c.text, style: XlsxStyle(fillArgb: c.fill, wrap: true)),
    );
  });
  sheet.merges.addAll(merges);
  return buildXlsx(
    sheet,
    XlsxProperties(
      title: 'T',
      created: DateTime.utc(2026, 1, 1),
      keywords: withMarker ? templateMarker(order) : '',
    ),
  );
}

const ExcelTemplateTexts _texts = ExcelTemplateTexts(
  sheetName: 'Timetable',
  title: 'Weekly timetable',
  hint: 'Fill in your activities.',
  timeHeader: 'Time',
  notes: ['Note one', 'Note two'],
);

void main() {
  group('fixtures built independently of the importer (openpyxl, '
      'LibreOffice, hand-written XML)', () {
    test('merged blocks, written times, same-half-hour activities, colors', () {
      _expectFixture('basic_en');
    });

    test('the same file after LibreOffice re-saved it', () {
      _expectFixture('basic_en_lo');
    });

    test('Arabic template: Saturday first, direction marks around times', () {
      _expectFixture('arabic_saturday');
      final r = parseExcelTimetable(_fixture('arabic_saturday.xlsx'));
      expect(r.dayOrder, [6, 7, 1, 2, 3, 4, 5]);
    });

    test('an untouched template holds no activity', () {
      _expectFixture('empty_template');
    });

    test('theme colors with tints equal what LibreOffice paints', () {
      _expectFixture('theme_tint', colorTolerance: 1);
    });

    test('theme colors of the Office 2013 palette (theme read from the file)', () {
      _expectFixture('theme_tint_2013', colorTolerance: 1);
    });

    test('indexed palette colors', () {
      _expectFixture('indexed');
    });

    test('invalid times are reported and skipped, never "fixed"', () {
      _expectFixture('invalid_times');
    });

    test('pattern and gradient fills: no color, reported', () {
      _expectFixture('unsupported_fill');
    });

    test('merges across days, past the grid, into the time column; '
        'nameless colored cells', () {
      _expectFixture('merges_edge');
    });

    test('headers unreadable: order recovered from the file marker', () {
      _expectFixture('fallback_marker');
    });

    test('inline and rich strings, escapes, odd cell types, cell without r=', () {
      _expectFixture('strings_raw');
    });

    test('text hidden under a merge is reported, not dropped', () {
      _expectFixture('hidden_in_merge');
    });

    test('a repeated and a missing time label are reported', () {
      _expectFixture('duplicate_rows');
    });

    test('a valid workbook that is not the timetable', () {
      final exp = _expected('not_a_timetable');
      final r = parseExcelTimetable(_fixture('not_a_timetable.xlsx'));
      expect(r.failure?.name, exp['failure']);
      expect(r.activities, isEmpty);
    });
  });

  group('files that are not a readable .xlsx', () {
    final cases = (jsonDecode(File('$_dir/broken_files.expected.json')
            .readAsStringSync()) as Map<String, dynamic>)
        .cast<String, String>();

    for (final entry in cases.entries) {
      test('${entry.key} -> ${entry.value}', () {
        final r = parseExcelTimetable(_fixture(entry.key));
        expect(r.ok, isFalse);
        expect(r.failure?.name, entry.value);
        expect(r.activities, isEmpty);
      });
    }

    test('empty and tiny inputs', () {
      for (final bytes in [
        <int>[],
        [0x50],
        [0x50, 0x4B],
        [1, 2, 3],
      ]) {
        final r = parseExcelTimetable(Uint8List.fromList(bytes));
        expect(r.failure, ImportFailure.notAnXlsx, reason: '$bytes');
      }
    });

    test('a zip signature followed by junk is a corrupt file', () {
      final bytes = Uint8List.fromList(
          [0x50, 0x4B, 0x03, 0x04, ...List<int>.generate(300, (i) => i % 251)]);
      expect(parseExcelTimetable(bytes).failure, ImportFailure.corruptFile);
    });

    test('an unreasonably large file is refused before it is opened', () {
      final huge = Uint8List(21 * 1024 * 1024);
      expect(parseExcelTimetable(huge).failure, ImportFailure.tooLarge);
    });

    test('random damage never throws', () {
      final good = _fixture('basic_en.xlsx');
      final random = Random(7);
      for (var n = 0; n < 300; n++) {
        final b = Uint8List.fromList(good);
        switch (n % 4) {
          case 0:
            {
              // Truncate.
              final cut = random.nextInt(b.length);
              final r = parseExcelTimetable(Uint8List.sublistView(b, 0, cut));
              expect(r.ok == (r.failure == null), isTrue);
            }
          case 1:
            {
              final flips = 1 + random.nextInt(20);
              for (var k = 0; k < flips; k++) {
                b[random.nextInt(b.length)] ^= 1 + random.nextInt(255);
              }
              expect(() => parseExcelTimetable(b), returnsNormally);
            }
          case 2:
            {
              final from = random.nextInt(b.length);
              final to = min(b.length, from + 1 + random.nextInt(200));
              for (var k = from; k < to; k++) {
                b[k] = random.nextInt(256);
              }
              expect(() => parseExcelTimetable(b), returnsNormally);
            }
          default:
            {
              final junk = Uint8List.fromList(List<int>.generate(
                  random.nextInt(3000), (_) => random.nextInt(256)));
              expect(() => parseExcelTimetable(junk), returnsNormally);
            }
        }
      }
    });
  });

  group('the app\'s own template and writer', () {
    test('the generated empty template is read in all four languages', () {
      for (final lang in ['en', 'fr', 'es', 'ar']) {
        final bytes = buildTimetableTemplate(languageCode: lang, texts: _texts);
        final r = parseExcelTimetable(bytes);
        expect(r.ok, isTrue, reason: lang);
        expect(r.activities, isEmpty, reason: lang);
        expect(r.dayOrder, weekdayOrder(weekStartWeekdayFor(lang)), reason: lang);
        // Only "nothing in it": no structural complaint about the template.
        expect([for (final i in r.issues) i.code], [ImportIssueCode.noActivities],
            reason: lang);
      }
    });

    test('colors written by the app\'s writer are read back exactly', () {
      final r = parseExcelTimetable(_workbook(
        cells: {
          'B20': (text: 'Mathematics', fill: 0xFFFFC000),
          'C20': (text: 'Physics', fill: 0xFF0070C0),
          'D20': (text: 'Chemistry', fill: 0xFF92D050),
        },
        merges: ['B20:B23'],
      ));
      expect(r.ok, isTrue);
      final byTitle = {for (final a in r.activities) a.title: a};
      expect(byTitle['Mathematics']!.colorArgb, 0xFFFFC000);
      expect(byTitle['Mathematics']!.startMin, 480);
      expect(byTitle['Mathematics']!.endMin, 600); // 4 rows x 30 min
      expect(byTitle['Physics']!.colorArgb, 0xFF0070C0);
      expect(byTitle['Chemistry']!.colorArgb, 0xFF92D050);
      expect(r.issues, isEmpty);
    });

    test('white and no fill mean no custom color', () {
      final r = parseExcelTimetable(_workbook(cells: {
        'B20': (text: 'White', fill: 0xFFFFFFFF),
        'B22': (text: 'None', fill: null),
      }));
      expect(r.activities.map((a) => a.colorArgb), [null, null]);
    });

    test('the last half hour ends at 24:00', () {
      final r = parseExcelTimetable(_workbook(
        cells: {'B50': (text: 'Late', fill: 0xFFD9D2E9)},
        merges: ['B50:B51'],
      ));
      expect(r.activities.single.startMin, 1380);
      expect(r.activities.single.endMin, 1440);
    });

    test('a written time overrides the merged cell boundaries', () {
      final r = parseExcelTimetable(_workbook(
        cells: {'B20': (text: 'Maths 08:00-10:20', fill: 0xFFFFC000)},
        merges: ['B20:B23'],
      ));
      final a = r.activities.single;
      expect([a.startMin, a.endMin, a.explicitTime], [480, 620, true]);
    });

    test('two activities in the same half hour keep their own colors', () {
      final r = parseExcelTimetable(_workbook(cells: {
        'B20': (text: 'Maths 08:00-08:20', fill: 0xFFFF0000),
        'B19': (text: 'Reading 08:20-08:30', fill: 0xFF0000FF),
      }));
      final byTitle = {for (final a in r.activities) a.title: a};
      expect([byTitle['Maths']!.startMin, byTitle['Maths']!.endMin], [480, 500]);
      expect(byTitle['Maths']!.colorArgb, 0xFFFF0000);
      expect([byTitle['Reading']!.startMin, byTitle['Reading']!.endMin], [500, 510]);
      expect(byTitle['Reading']!.colorArgb, 0xFF0000FF);
      expect(r.issues, isEmpty, reason: 'a nearby cell is not a problem');
    });

    test('an Arabic file maps columns Saturday-first', () {
      final r = parseExcelTimetable(_workbook(lang: 'ar', cells: {
        'B20': (text: 'First', fill: null),
        'C20': (text: 'Second', fill: null),
        'H20': (text: 'Last', fill: null),
      }));
      final byTitle = {for (final a in r.activities) a.title: a.weekday};
      expect(byTitle, {'First': 6, 'Second': 7, 'Last': 5});
      expect(r.dayOrder, [6, 7, 1, 2, 3, 4, 5]);
    });

    test('unreadable headers fall back to the recorded order', () {
      final r = parseExcelTimetable(_workbook(
        lang: 'ar',
        unreadableHeaders: true,
        cells: {'B20': (text: 'First', fill: null)},
      ));
      expect(r.ok, isTrue);
      expect(r.activities.single.weekday, 6);
      expect([for (final i in r.issues) i.code],
          [ImportIssueCode.headersFromMarker]);
    });

    test('unreadable headers and no marker is a clear failure', () {
      final r = parseExcelTimetable(_workbook(
        unreadableHeaders: true,
        withMarker: false,
        cells: {'B20': (text: 'First', fill: null)},
      ));
      expect(r.failure, ImportFailure.weekdayColumns);
      expect(r.activities, isEmpty);
    });

    test('a file written in one language is read the same in any app language',
        () {
      // The parser takes no language: names are recognized in all four.
      for (final lang in ['en', 'fr', 'es', 'ar']) {
        final r = parseExcelTimetable(_workbook(
          lang: lang,
          cells: {'B20': (text: 'X', fill: null)},
        ));
        expect(r.activities.single.weekday, weekStartWeekdayFor(lang),
            reason: lang);
      }
    });
  });

  group('results are well-formed', () {
    test('activities are sorted by day (sheet order), then time', () {
      final r = parseExcelTimetable(_workbook(cells: {
        'D30': (text: 'Wed late', fill: null),
        'B22': (text: 'Mon', fill: null),
        'B20': (text: 'Mon early', fill: null),
        'C24': (text: 'Tue', fill: null),
      }));
      expect(r.activities.map((a) => a.title),
          ['Mon early', 'Mon', 'Tue', 'Wed late']);
    });

    test('every issue has a severity and a stable code name', () {
      for (final code in ImportIssueCode.values) {
        expect(code.severity, isA<ImportSeverity>());
        expect(code.name, isNotEmpty);
      }
      expect(ImportIssueCode.invalidTime.severity, ImportSeverity.error);
      expect(ImportIssueCode.missingName.severity, ImportSeverity.warning);
      expect(ImportIssueCode.headersFromMarker.severity, ImportSeverity.info);
    });
  });
}
