import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/timetable/domain/time_range_parser.dart';

const _d = '\u2013'; // en dash

/// Splits [text] after the same normalization the importer applies.
List<TextSegment> _split(String text) =>
    splitActivities(normalizeCellText(text));

void _expectOne(String text, String title, int start, int end) {
  final s = _split(text);
  expect(s.length, 1, reason: text);
  expect(s.single.title, title, reason: text);
  expect(s.single.problem, isNull, reason: text);
  expect(s.single.range, TimeRange(start, end), reason: text);
}

void _expectProblem(String text, TimeProblem problem) {
  final s = _split(text);
  expect(s.length, 1, reason: text);
  expect(s.single.range, isNull, reason: text);
  expect(s.single.problem, problem, reason: text);
  expect(s.single.hasRange, isTrue, reason: text);
}

void main() {
  group('written ranges: the formats from the specification', () {
    test('hyphen, en dash, spaces around the dash, and "to"', () {
      _expectOne('Mathematics 08:00-10:20', 'Mathematics', 480, 620);
      _expectOne('Mathematics 08:00${_d}10:20', 'Mathematics', 480, 620);
      _expectOne('Mathematics 08:00 $_d 10:20', 'Mathematics', 480, 620);
      _expectOne('Mathematics 08:00 to 10:20', 'Mathematics', 480, 620);
      _expectOne('Mathematics 08:00 TO 10:20', 'Mathematics', 480, 620);
      _expectOne('Physics 10:25 $_d 11:30', 'Physics', 625, 690);
    });

    test('exact times are kept exactly, never rounded to the half hour', () {
      _expectOne('A 08:00-10:20', 'A', 480, 620);
      _expectOne('A 10:25-11:30', 'A', 625, 690);
      _expectOne('A 08:20-08:30', 'A', 500, 510);
    });

    test('the name before a colon, in brackets, or after the range', () {
      _expectOne('Mathematics: 08:00-10:20', 'Mathematics', 480, 620);
      _expectOne('Maths (08:00$_d' '09:00)', 'Maths', 480, 540);
      _expectOne('Maths [08:00-09:00]', 'Maths', 480, 540);
      _expectOne('Maths ( 08:00 - 09:00 )', 'Maths', 480, 540);
      _expectOne('8:00-9:00 Maths', 'Maths', 480, 540);
    });

    test('other dashes and the words for "to" in the app languages', () {
      _expectOne('Maths 08:00\u221209:00', 'Maths', 480, 540); // minus sign
      _expectOne('Maths 08:00\u201109:00', 'Maths', 480, 540); // non-breaking
      _expectOne('Maths 08:00 \u00e0 09:00', 'Maths', 480, 540); // French
      _expectOne('Mates 08:00 a 09:00', 'Mates', 480, 540); // Spanish
      _expectOne('\u0631\u064a\u0627\u0636\u064a\u0627\u062a 08:00 \u0625\u0644\u0649 09:00',
          '\u0631\u064a\u0627\u0636\u064a\u0627\u062a', 480, 540); // Arabic
      _expectOne('\u0631\u064a\u0627\u0636\u064a\u0627\u062a 08:00 \u0627\u0644\u0649 09:00',
          '\u0631\u064a\u0627\u0636\u064a\u0627\u062a', 480, 540);
    });

    test('Arabic-Indic digits and invisible direction marks are normalized', () {
      _expectOne('\u0631\u064a\u0627\u0636\u064a\u0627\u062a \u0660\u0668:\u0660\u0660$_d' '\u0660\u0669:\u0663\u0660',
          '\u0631\u064a\u0627\u0636\u064a\u0627\u062a', 480, 570);
      _expectOne('\u200eMaths \u200e08:00\u200e$_d' '\u200e09:00', 'Maths', 480, 540);
      _expectOne('Maths\u00a008:00$_d' '09:00', 'Maths', 480, 540); // no-break space
    });

    test('the whole day is allowed: 00:00 start and 24:00 end', () {
      _expectOne('A 00:00$_d' '00:30', 'A', 0, 30);
      _expectOne('A 23:00$_d' '24:00', 'A', 1380, 1440);
    });

    test('text that only looks like a time is not a range', () {
      expect(_split('Alarm 08:00:30-09:00').single.hasRange, isFalse);
      expect(_split('Room 12-13').single.hasRange, isFalse);
      expect(_split('Maths 8.00-9.00').single.hasRange, isFalse);
    });
  });

  group('invalid ranges are refused, never "fixed"', () {
    test('not a clock time', () {
      _expectProblem('A 25:00$_d' '26:00', TimeProblem.invalidClock);
      _expectProblem('A 12:75$_d' '13:00', TimeProblem.invalidClock);
    });

    test('outside 00:00-24:00', () {
      _expectProblem('A 24:00$_d' '24:30', TimeProblem.outOfDay);
      _expectProblem('A 23:30$_d' '24:30', TimeProblem.outOfDay);
    });

    test('the start must be earlier than the end (no crossing midnight)', () {
      _expectProblem('A 10:20$_d' '08:00', TimeProblem.notIncreasing);
      _expectProblem('A 22:00$_d' '02:00', TimeProblem.notIncreasing);
      _expectProblem('A 08:00$_d' '08:00', TimeProblem.notIncreasing);
    });

    test('the range text is kept for the message', () {
      final s = _split('A 25:00$_d' '26:00').single;
      expect(s.rangeText, '25:00$_d' '26:00');
      expect(s.title, 'A');
    });
  });

  group('several activities in one cell', () {
    test('one per line, each with its own range', () {
      final s = _split('Reading 08:00-08:20\nWriting 08:20-08:30');
      expect(s.map((e) => e.title), ['Reading', 'Writing']);
      expect(s[0].range, const TimeRange(480, 500));
      expect(s[1].range, const TimeRange(500, 510));
    });

    test('the name on the line above the range', () {
      _expectOne('Yoga\n18:00$_d' '19:30', 'Yoga', 1080, 1170);
      final s = _split('Maths\n08:00$_d' '09:00\nPhysics\n09:05$_d' '10:00');
      expect(s.map((e) => e.title), ['Maths', 'Physics']);
    });

    test('several ranges on one line', () {
      final s = _split('Maths 08:00$_d' '09:00 Physics 09:00$_d' '10:00');
      expect(s.map((e) => e.title), ['Maths', 'Physics']);
      expect(s[1].range, const TimeRange(540, 600));
    });

    test('names after their ranges when the text starts with a range', () {
      final s = _split('08:00$_d' '10:20\nMaths\n10:25$_d' '11:30\nPhysics');
      expect(s.map((e) => e.title), ['Maths', 'Physics']);
      expect(s[0].range, const TimeRange(480, 620));
      expect(s[1].range, const TimeRange(625, 690));
    });

    test('text left after the last range joins the last name', () {
      _expectOne('Maths 08:00$_d' '09:00\nRoom 12', 'Maths Room 12', 480, 540);
      _expectOne('Maths (08:00$_d' '09:00) Room 12', 'Maths Room 12', 480, 540);
    });

    test('a range with no name gives an empty title (reported as missing)', () {
      final s = _split('09:00$_d' '10:00');
      expect(s.single.title, '');
      expect(s.single.range, const TimeRange(540, 600));
    });
  });

  group('no written range', () {
    test('the whole text is one name, lines joined', () {
      expect(_split('Maths').single.title, 'Maths');
      expect(_split('Maths\nRoom 12').single.title, 'Maths Room 12');
      expect(_split('Maths').single.range, isNull);
      expect(_split('Maths').single.hasRange, isFalse);
    });

    test('a lone time is detected, a range is not "loose"', () {
      expect(hasLooseTime('Gym at 18:00'), isTrue);
      expect(hasLooseTime('18:00'), isTrue);
      expect(hasLooseTime('Gym 18:00$_d' '19:00'), isFalse);
      expect(hasLooseTime('Maths 08:00:30'), isFalse);
      expect(hasLooseTime('Maths'), isFalse);
    });
  });

  group('titles are tidied', () {
    test('separators, empty brackets and spaces', () {
      expect(cleanTitle('- Maths :'), 'Maths');
      expect(cleanTitle('Maths ()'), 'Maths');
      expect(cleanTitle('Maths [ ] -'), 'Maths');
      expect(cleanTitle('  Maths   Room  '), 'Maths Room');
      expect(cleanTitle('()'), '');
    });

    test('real brackets in a name are kept', () {
      expect(cleanTitle('(A) Maths'), '(A) Maths');
      expect(_split('(A) Maths 09:00$_d' '10:00').single.title, '(A) Maths');
      expect(_split('Maths (note) 08:00$_d' '09:00').single.title, 'Maths (note)');
    });
  });
}
