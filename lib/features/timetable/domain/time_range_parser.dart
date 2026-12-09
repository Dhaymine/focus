/// Reads the activity text of a timetable cell: the name and, when the user
/// wrote one, the exact time range ("08:00-10:20", "08:00 – 10:20",
/// "08:00 to 10:20"). Pure Dart, no Excel and no Flutter.
///
/// Rules (from the specification):
///  * a written time range is authoritative;
///  * start must be earlier than end, both inside 00:00-24:00;
///  * times are never rounded to the nearest half hour.
library;

/// A valid range, in minutes after midnight. [end] may be 1440 (24:00).
class TimeRange {
  const TimeRange(this.start, this.end);

  final int start;
  final int end;

  @override
  bool operator ==(Object other) =>
      other is TimeRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'TimeRange($start-$end)';
}

/// Why a written range was refused.
enum TimeProblem {
  /// A value that is not a clock time: "25:00", "12:75".
  invalidClock,

  /// Outside the day: a start of 24:00 or an end after 24:00.
  outOfDay,

  /// The end is not later than the start. This includes ranges that would
  /// cross midnight ("22:00-02:00"): an activity must end by 24:00.
  notIncreasing,
}

/// One activity found in a cell's text.
class TextSegment {
  const TextSegment({
    required this.title,
    this.range,
    this.problem,
    this.rangeText = '',
  });

  /// The activity name, cleaned up; empty when the text gave none.
  final String title;

  /// The written range when it is valid.
  final TimeRange? range;

  /// Set when a range was written but is not valid ([range] is then null).
  final TimeProblem? problem;

  /// The range as the user wrote it ("08:00 – 10:20"); empty when none.
  final String rangeText;

  /// True when the user wrote a range, valid or not.
  bool get hasRange => rangeText.isNotEmpty;

  @override
  String toString() =>
      'TextSegment("$title" ${hasRange ? '$rangeText ' : ''}$range $problem)';
}

bool _invisible(int r) =>
    (r >= 0x200B && r <= 0x200F) || // zero-width and direction marks
    (r >= 0x202A && r <= 0x202E) ||
    (r >= 0x2066 && r <= 0x2069) ||
    r == 0x061C || // Arabic letter mark
    r == 0xFEFF;

/// Prepares text read from a cell: drops invisible direction marks (Arabic
/// text carries them), turns non-breaking spaces into spaces, converts Arabic
/// -Indic, Persian and full-width digits to 0-9, and a full-width colon to ":".
String normalizeCellText(String raw) {
  final b = StringBuffer();
  for (final r in raw.runes) {
    if (_invisible(r)) continue;
    if (r == 0xA0 || r == 0x2007 || r == 0x202F) {
      b.write(' ');
    } else if (r >= 0x0660 && r <= 0x0669) {
      b.writeCharCode(0x30 + r - 0x0660);
    } else if (r >= 0x06F0 && r <= 0x06F9) {
      b.writeCharCode(0x30 + r - 0x06F0);
    } else if (r >= 0xFF10 && r <= 0xFF19) {
      b.writeCharCode(0x30 + r - 0xFF10);
    } else if (r == 0xFF1A || r == 0x2236) {
      b.write(':');
    } else {
      b.writeCharCode(r);
    }
  }
  return b.toString().replaceAll('\r\n', '\n').replaceAll('\r', '\n');
}

// "H:MM", a separator (a dash of any kind, "to", or the word for "to" in
// French / Spanish / Arabic), "H:MM". The lookarounds stop it from matching
// inside longer numbers such as 08:00:30. An opening ( or [ right before the
// range and a closing ) or ] right after it belong to the range, so
// "Maths (08:00-09:00)" leaves the title "Maths" and not "Maths ( )".
// The wrappers are non-capturing: groups 1-4 are the four numbers.
final RegExp _rangeRe = RegExp(
  r'(?:[(\[]\s*)?'
  r'(?<![\d:])(\d{1,2}):(\d{2})\s*'
  r'(?:[-\u2010-\u2015\u2212]|to|à|a|إلى|الى)'
  r'\s*(\d{1,2}):(\d{2})(?![\d:])'
  r'(?:\s*[)\]])?',
  caseSensitive: false,
);

final RegExp _looseTimeRe = RegExp(r'(?<![\d:])\d{1,2}:\d{2}(?![\d:])');
final RegExp _spaces = RegExp(r'\s+');
final RegExp _emptyBrackets = RegExp(r'\(\s*\)|\[\s*\]|\{\s*\}');

const String _separators =
    ' :|,;\u00B7\u2022/\\-\u2010\u2011\u2012\u2013\u2014\u2015\u2212';

String _trimSeparators(String s) {
  var start = 0;
  var end = s.length;
  while (start < end && _separators.contains(s[start])) {
    start++;
  }
  while (end > start && _separators.contains(s[end - 1])) {
    end--;
  }
  return s.substring(start, end);
}

/// Tidies a title: single spaces, no empty brackets left where a range was
/// ("Maths ()"), no dangling separators ("Maths:", "- Maths").
String cleanTitle(String raw) {
  var s = raw.replaceAll(_spaces, ' ').trim();
  while (_emptyBrackets.hasMatch(s)) {
    s = s.replaceAll(_emptyBrackets, ' ').replaceAll(_spaces, ' ').trim();
  }
  return _trimSeparators(s);
}

TimeProblem? _check(int h1, int m1, int h2, int m2) {
  if (m1 > 59 || m2 > 59 || h1 > 24 || h2 > 24) return TimeProblem.invalidClock;
  if (h1 == 24 || (h2 == 24 && m2 > 0)) return TimeProblem.outOfDay;
  if (h2 * 60 + m2 <= h1 * 60 + m1) return TimeProblem.notIncreasing;
  return null;
}

String _join(String a, String b) =>
    [a, b].where((x) => x.isNotEmpty).join(' ');

/// Splits a cell's (normalized) text into activities.
///
///  * No written range: one activity, the whole text is its name.
///  * Each written range makes one activity. The name is the text on one side
///    of it: if the text starts with a name, names come BEFORE their ranges
///    ("Maths 08:00-09:00", or the name on the line above the range); if the
///    text starts with a range, names come AFTER their ranges. Text left over
///    after the last range joins the last activity's name.
///
/// So several activities can share one cell, each with its own range:
/// "Reading 08:00-08:20\nWriting 08:20-08:30".
List<TextSegment> splitActivities(String text) {
  final matches = _rangeRe.allMatches(text).toList();
  if (matches.isEmpty) return [TextSegment(title: cleanTitle(text))];

  final chunks = <String>[];
  var cursor = 0;
  for (final m in matches) {
    chunks.add(text.substring(cursor, m.start));
    cursor = m.end;
  }
  chunks.add(text.substring(cursor));
  final cleaned = chunks.map(cleanTitle).toList();
  final n = matches.length;

  final titles = List<String>.filled(n, '');
  if (cleaned.first.isNotEmpty) {
    for (var i = 0; i < n; i++) {
      titles[i] = cleaned[i];
    }
    titles[n - 1] = _join(titles[n - 1], cleaned[n]);
  } else {
    for (var i = 0; i < n; i++) {
      titles[i] = cleaned[i + 1];
    }
  }

  final out = <TextSegment>[];
  for (var i = 0; i < n; i++) {
    final m = matches[i];
    final h1 = int.parse(m.group(1)!);
    final m1 = int.parse(m.group(2)!);
    final h2 = int.parse(m.group(3)!);
    final m2 = int.parse(m.group(4)!);
    final problem = _check(h1, m1, h2, m2);
    out.add(TextSegment(
      title: titles[i],
      range: problem == null ? TimeRange(h1 * 60 + m1, h2 * 60 + m2) : null,
      problem: problem,
      rangeText: m.group(0)!,
    ));
  }
  return out;
}

/// True when the text holds a time such as "18:00" that is not part of a
/// range (so it is not used as a time).
bool hasLooseTime(String text) =>
    _looseTimeRe.hasMatch(text.replaceAll(_rangeRe, ' '));
