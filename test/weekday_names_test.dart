import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/timetable/domain/excel_layout.dart';
import 'package:focus/features/timetable/domain/timetable_models.dart';
import 'package:focus/features/timetable/domain/weekday_names.dart';

void main() {
  group('week order follows the app convention', () {
    test('Arabic starts on Saturday, other languages on Monday', () {
      expect(weekStartWeekdayFor('ar'), DateTime.saturday);
      expect(weekStartWeekdayFor('en'), DateTime.monday);
      expect(weekStartWeekdayFor('fr'), DateTime.monday);
      expect(weekStartWeekdayFor('es'), DateTime.monday);
      expect(weekStartWeekdayFor('de'), DateTime.monday); // unknown language
    });

    test('weekdayOrder rotates the seven days from the first day', () {
      expect(weekdayOrder(DateTime.monday), [1, 2, 3, 4, 5, 6, 7]);
      expect(weekdayOrder(DateTime.saturday), [6, 7, 1, 2, 3, 4, 5]);
      expect(weekdayOrder(DateTime.sunday), [7, 1, 2, 3, 4, 5, 6]);
    });
  });

  group('weekday names', () {
    test('each language has seven distinct names', () {
      for (final lang in ['en', 'fr', 'es', 'ar']) {
        final names = weekdayLabels(lang);
        expect(names.length, 7, reason: lang);
        expect(names.toSet().length, 7, reason: lang);
      }
    });

    test('unknown language falls back to English', () {
      expect(weekdayLabels('de'), weekdayLabels('en'));
    });

    test('every full name of every language is recognized as its weekday', () {
      for (final lang in ['en', 'fr', 'es', 'ar']) {
        final names = weekdayLabels(lang);
        for (var i = 0; i < 7; i++) {
          expect(weekdayFromLabel(names[i]), i + 1, reason: '$lang ${names[i]}');
        }
      }
    });

    test('recognition ignores case, accents, spaces and punctuation', () {
      expect(weekdayFromLabel('MONDAY'), 1);
      expect(weekdayFromLabel('  lundi  '), 1);
      expect(weekdayFromLabel('Mon.'), 1);
      expect(weekdayFromLabel('MIÉRCOLES'), 3);
      expect(weekdayFromLabel('miercoles'), 3);
      expect(weekdayFromLabel('Sábado'), 6);
      expect(weekdayFromLabel('sabado'), 6);
      expect(weekdayFromLabel('Thurs'), 4);
      expect(weekdayFromLabel('Sam'), 6);
      expect(weekdayFromLabel('Dim'), 7);
    });

    test('Arabic spellings with different hamza / alef forms agree', () {
      expect(weekdayFromLabel('الأربعاء'), 3);
      expect(weekdayFromLabel('الاربعاء'), 3);
      expect(weekdayFromLabel('الأحد'), 7);
      expect(weekdayFromLabel('الاحد'), 7);
      expect(weekdayFromLabel('الإثنين'), 1);
      expect(weekdayFromLabel('الأثنين'), 1);
      expect(weekdayFromLabel('السبت'), 6);
      // Invisible direction marks that Excel on some systems adds.
      expect(weekdayFromLabel('\u200Fالسبت\u200F'), 6);
    });

    test('a header with a date after the name still names the day', () {
      expect(weekdayFromLabel('Monday 08/12'), 1);
      expect(weekdayFromLabel('Lundi\n8'), 1);
    });

    test('text that is not a weekday gives null', () {
      expect(weekdayFromLabel('Time'), isNull);
      expect(weekdayFromLabel('Heure'), isNull);
      expect(weekdayFromLabel('الوقت'), isNull);
      expect(weekdayFromLabel(''), isNull);
      expect(weekdayFromLabel('   '), isNull);
      expect(weekdayFromLabel('Mathematics'), isNull);
    });
  });

  group('ExcelLayout', () {
    test('column letters', () {
      expect(ExcelLayout.colLetter(1), 'A');
      expect(ExcelLayout.colLetter(8), 'H');
      expect(ExcelLayout.colLetter(26), 'Z');
      expect(ExcelLayout.colLetter(27), 'AA');
      expect(ExcelLayout.colLetter(52), 'AZ');
      expect(ExcelLayout.colLetter(53), 'BA');
      expect(ExcelLayout.cellRef(4, 2), 'B4');
    });

    test('the grid is 48 rows from row 4 to row 51', () {
      expect(ExcelLayout.firstGridRow, 4);
      expect(ExcelLayout.lastGridRow, 51);
      expect(ExcelLayout.indexOfExcelRow(4), 0);
      expect(ExcelLayout.indexOfExcelRow(51), 47);
      expect(ExcelLayout.indexOfExcelRow(3), isNull);
      expect(ExcelLayout.indexOfExcelRow(52), isNull);
    });

    test('time labels cover the whole day in 30-minute steps', () {
      expect(ExcelLayout.timeLabel(0), '00:00\u201300:30');
      expect(ExcelLayout.timeLabel(1), '00:30\u201301:00');
      expect(ExcelLayout.timeLabel(16), '08:00\u201308:30');
      expect(ExcelLayout.timeLabel(17), '08:30\u201309:00');
      expect(ExcelLayout.timeLabel(46), '23:00\u201323:30');
      expect(ExcelLayout.timeLabel(47), '23:30\u201324:00');
    });

    test('full-hour rows are the even indexes', () {
      expect(ExcelLayout.isFullHour(0), isTrue);
      expect(ExcelLayout.isFullHour(1), isFalse);
      expect(ExcelLayout.isFullHour(16), isTrue);
      expect(ExcelLayout.isFullHour(17), isFalse);
    });

    test('17 pt rows: an hour is 34 pt and the grid is 816 pt', () {
      expect(ExcelLayout.rowHeightPt, 17);
      expect(ExcelLayout.rowHeightPt * 2, 34);
      expect(ExcelLayout.rowHeightPt * ExcelLayout.rowsPerDay, 24 * 34);
    });
  });
}
