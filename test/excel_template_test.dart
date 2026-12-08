import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/timetable/data/excel_template_builder.dart';
import 'package:focus/features/timetable/domain/excel_layout.dart';
import 'package:focus/features/timetable/domain/timetable_models.dart';
import 'package:focus/features/timetable/domain/weekday_names.dart';
import 'package:xml/xml.dart';

const _texts = ExcelTemplateTexts(
  sheetName: 'Timetable',
  title: 'Weekly timetable',
  hint: 'Fill in your activities.',
  timeHeader: 'Time',
  notes: ['Note one', 'Note two'],
);

/// Reads the generated file like any spreadsheet program would: through the
/// zip parts, the sheet XML, and the style table each cell points to.
class _Xlsx {
  _Xlsx(Uint8List bytes) : _zip = ZipDecoder().decodeBytes(bytes) {
    sheet = XmlDocument.parse(part('xl/worksheets/sheet1.xml'));
    styles = XmlDocument.parse(part('xl/styles.xml'));
  }

  final Archive _zip;
  late final XmlDocument sheet;
  late final XmlDocument styles;

  bool has(String name) => _zip.findFile(name) != null;

  String part(String name) {
    final f = _zip.findFile(name);
    if (f == null) throw StateError('missing part $name');
    return utf8.decode(f.content as List<int>);
  }

  XmlElement? cell(String ref) {
    for (final c in sheet.findAllElements('c')) {
      if (c.getAttribute('r') == ref) return c;
    }
    return null;
  }

  String text(String ref) =>
      cell(ref)?.findAllElements('t').map((t) => t.innerText).join() ?? '';

  XmlElement _xf(String ref) {
    final c = cell(ref);
    if (c == null) throw StateError('no cell $ref');
    final index = int.parse(c.getAttribute('s') ?? '0');
    return styles
        .findAllElements('cellXfs')
        .first
        .childElements
        .toList()[index];
  }

  /// ARGB of the solid fill the cell shows, or null when it has none.
  int? fill(String ref) {
    final id = int.parse(_xf(ref).getAttribute('fillId')!);
    final fill = styles.findAllElements('fills').first.childElements.toList()[id];
    final pattern = fill.findElements('patternFill').first;
    if (pattern.getAttribute('patternType') != 'solid') return null;
    return int.parse(
      pattern.findElements('fgColor').first.getAttribute('rgb')!,
      radix: 16,
    );
  }

  bool bold(String ref) {
    final id = int.parse(_xf(ref).getAttribute('fontId')!);
    final font = styles.findAllElements('fonts').first.childElements.toList()[id];
    return font.findElements('b').isNotEmpty;
  }

  int numFmt(String ref) => int.parse(_xf(ref).getAttribute('numFmtId')!);

  double? rowHeight(int row) {
    for (final r in sheet.findAllElements('row')) {
      if (r.getAttribute('r') == '$row') {
        return double.tryParse(r.getAttribute('ht') ?? '');
      }
    }
    return null;
  }

  bool rowExists(int row) =>
      sheet.findAllElements('row').any((r) => r.getAttribute('r') == '$row');

  List<String> get merges => [
        for (final m in sheet.findAllElements('mergeCell')) m.getAttribute('ref')!,
      ];
}

_Xlsx _build(String lang) =>
    _Xlsx(buildTimetableTemplate(languageCode: lang, texts: _texts));

void main() {
  group('template package', () {
    test('is a valid zip with every part a spreadsheet program needs', () {
      final x = _build('en');
      for (final name in [
        '[Content_Types].xml',
        '_rels/.rels',
        'xl/workbook.xml',
        'xl/_rels/workbook.xml.rels',
        'xl/styles.xml',
        'xl/worksheets/sheet1.xml',
        'docProps/core.xml',
      ]) {
        expect(x.has(name), isTrue, reason: name);
        // Every part must be well-formed XML.
        expect(() => XmlDocument.parse(x.part(name)), returnsNormally,
            reason: name);
      }
    });

    test('has one sheet with the localized name', () {
      final wb = XmlDocument.parse(_build('en').part('xl/workbook.xml'));
      final sheets = wb.findAllElements('sheet').toList();
      expect(sheets.length, 1);
      expect(sheets.single.getAttribute('name'), 'Timetable');
    });
  });

  group('time column', () {
    final x = _build('en');

    test('48 rows of 30 minutes, exactly 00:00-00:30 ... 23:30-24:00', () {
      for (var i = 0; i < 48; i++) {
        expect(x.text('A${4 + i}'), ExcelLayout.timeLabel(i), reason: 'row $i');
      }
      expect(x.text('A4'), '00:00\u201300:30');
      expect(x.text('A5'), '00:30\u201301:00');
      expect(x.text('A51'), '23:30\u201324:00');
      // Nothing above or below the grid belongs to the time column.
      expect(x.text('A52'), '');
    });

    test('full hours are #B4C7E7 and bold, half hours #E7EEF8 and regular', () {
      for (var i = 0; i < 48; i++) {
        final ref = 'A${4 + i}';
        final full = i.isEven;
        expect(x.fill(ref), full ? 0xFFB4C7E7 : 0xFFE7EEF8, reason: ref);
        expect(x.bold(ref), full, reason: ref);
      }
      // The examples from the specification.
      expect(x.text('A20'), '08:00\u201308:30');
      expect(x.fill('A20'), 0xFFB4C7E7);
      expect(x.text('A21'), '08:30\u201309:00');
      expect(x.fill('A21'), 0xFFE7EEF8);
      expect(x.fill('A22'), 0xFFB4C7E7); // 09:00-09:30
      expect(x.fill('A23'), 0xFFE7EEF8); // 09:30-10:00
    });
  });

  group('dimensions', () {
    test('every half-hour row is 17 pt; the grid equals 24 rows of 34 pt', () {
      final x = _build('en');
      var total = 0.0;
      for (var r = 4; r <= 51; r++) {
        expect(x.rowHeight(r), 17, reason: 'row $r');
        total += x.rowHeight(r)!;
      }
      expect(total, 816);
      expect(total, 24 * 34);
    });

    test('the table ends at row 51: row 52 is blank', () {
      final x = _build('en');
      expect(x.rowExists(52), isFalse);
    });
  });

  group('weekday header', () {
    test('follows the app week order and language', () {
      for (final lang in ['en', 'fr', 'es', 'ar']) {
        final x = _build(lang);
        final order = weekdayOrder(weekStartWeekdayFor(lang));
        final names = weekdayLabels(lang);
        expect(x.text('A3'), 'Time');
        for (var i = 0; i < 7; i++) {
          final ref = '${ExcelLayout.colLetter(2 + i)}3';
          expect(x.text(ref), names[order[i] - 1], reason: '$lang $ref');
          // What the template writes, the importer must recognize.
          expect(weekdayFromLabel(x.text(ref)), order[i], reason: '$lang $ref');
        }
      }
    });

    test('Arabic starts on Saturday; English, French, Spanish on Monday', () {
      expect(_build('ar').text('B3'), 'السبت');
      expect(_build('ar').text('C3'), 'الأحد');
      expect(_build('en').text('B3'), 'Monday');
      expect(_build('fr').text('B3'), 'Lundi');
      expect(_build('es').text('B3'), 'Lunes');
      expect(_build('en').text('H3'), 'Sunday');
      expect(_build('ar').text('H3'), 'الجمعة');
    });
  });

  group('the template is empty and ready to fill', () {
    final x = _build('en');

    test('all 336 day cells exist, with no text and no value', () {
      var count = 0;
      for (var r = 4; r <= 51; r++) {
        for (var c = 2; c <= 8; c++) {
          final ref = '${ExcelLayout.colLetter(c)}$r';
          final cell = x.cell(ref);
          expect(cell, isNotNull, reason: ref);
          expect(x.text(ref), '', reason: ref);
          expect(cell!.findAllElements('v'), isEmpty, reason: ref);
          count++;
        }
      }
      expect(count, 7 * 48);
    });

    test('day cells have no background color, so no color can be mistaken '
        'for an activity color', () {
      for (var r = 4; r <= 51; r++) {
        for (var c = 2; c <= 8; c++) {
          final ref = '${ExcelLayout.colLetter(c)}$r';
          expect(x.fill(ref), isNull, reason: ref);
        }
      }
    });

    test('day cells are formatted as Text so typed times stay as typed', () {
      expect(x.numFmt('B4'), 49);
      expect(x.numFmt('H51'), 49);
    });

    test('no merged range touches the grid (rows 4-51)', () {
      final re = RegExp(r'^([A-Z]+)(\d+):([A-Z]+)(\d+)$');
      for (final m in x.merges) {
        final g = re.firstMatch(m)!;
        final top = int.parse(g.group(2)!);
        final bottom = int.parse(g.group(4)!);
        expect(bottom < 4 || top > 51, isTrue, reason: m);
      }
    });

    test('no example activities anywhere: the only texts are title, hint, '
        'header, time labels and notes', () {
      final allowed = <String>{
        'Weekly timetable',
        'Fill in your activities.',
        'Time',
        ...weekdayLabels('en'),
        for (var i = 0; i < 48; i++) ExcelLayout.timeLabel(i),
        'Note one',
        'Note two',
      };
      for (final c in x.sheet.findAllElements('c')) {
        final t = c.findAllElements('t').map((e) => e.innerText).join();
        if (t.isNotEmpty) expect(allowed, contains(t));
      }
    });
  });

  group('layout around the grid', () {
    test('notes are written below the grid, after a blank row', () {
      final x = _build('en');
      expect(x.text('A53'), 'Note one');
      expect(x.text('A54'), 'Note two');
      expect(x.merges, containsAll(['A1:H1', 'A2:H2', 'A53:H53', 'A54:H54']));
    });

    test('header and time column stay in view while scrolling', () {
      final pane = _build('en').sheet.findAllElements('pane').single;
      expect(pane.getAttribute('state'), 'frozen');
      expect(pane.getAttribute('xSplit'), '1');
      expect(pane.getAttribute('ySplit'), '3');
      expect(pane.getAttribute('topLeftCell'), 'B4');
    });

    test('column widths: narrow time column, seven equal day columns', () {
      final cols = _build('en')
          .sheet
          .findAllElements('col')
          .map((c) => double.parse(c.getAttribute('width')!))
          .toList();
      expect(cols.length, 8);
      expect(cols.first, ExcelLayout.timeColWidth);
      expect(cols.skip(1).toSet(), {ExcelLayout.dayColWidth});
    });
  });

  group('importer marker', () {
    test('the file properties record the column order', () {
      for (final lang in ['en', 'fr', 'es', 'ar']) {
        final core = XmlDocument.parse(_build(lang).part('docProps/core.xml'));
        final keywords = core.findAllElements('cp:keywords').single.innerText;
        final order = weekdayOrder(weekStartWeekdayFor(lang));
        expect(keywords, templateMarker(order));
        expect(keywords, startsWith('FOCUS-TIMETABLE-V1 days='));
      }
      // One digit per weekday, no separators (a spreadsheet program may
      // rewrite commas in the keywords field when the user saves the file).
      expect(templateMarker([6, 7, 1, 2, 3, 4, 5]),
          'FOCUS-TIMETABLE-V1 days=6712345 slot=30');
      expect(templateMarker([1, 2, 3, 4, 5, 6, 7]),
          'FOCUS-TIMETABLE-V1 days=1234567 slot=30');
    });
  });
}
