/// Weekday names for the Excel timetable, in the four app languages.
///
/// One table drives both directions: the template writes these names as the
/// column headers, and the importer recognizes a header written in ANY of the
/// languages (so a file made in Arabic imports fine in an English app).
///
/// Values follow DateTime.weekday: 1 = Monday ... 7 = Sunday.
library;

/// Full names, index 0 = Monday ... index 6 = Sunday.
const Map<String, List<String>> weekdayNames = {
  'en': [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ],
  'fr': [
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi',
    'Dimanche',
  ],
  'es': [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ],
  'ar': [
    'الاثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ],
};

/// Extra spellings people use in a header, same order as [weekdayNames].
const Map<String, List<List<String>>> _abbreviations = {
  'en': [
    ['mon'],
    ['tue', 'tues'],
    ['wed'],
    ['thu', 'thur', 'thurs'],
    ['fri'],
    ['sat'],
    ['sun'],
  ],
  'fr': [
    ['lun'],
    ['mar'],
    ['mer'],
    ['jeu'],
    ['ven'],
    ['sam'],
    ['dim'],
  ],
  'es': [
    ['lun'],
    ['mar'],
    ['mie', 'mié'],
    ['jue'],
    ['vie'],
    ['sab', 'sáb'],
    ['dom'],
  ],
};

/// The seven names for [languageCode] (English when the language is unknown),
/// index 0 = Monday.
List<String> weekdayLabels(String languageCode) =>
    weekdayNames[languageCode] ?? weekdayNames['en']!;

const Map<String, String> _fold = {
  // Latin accents.
  'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ç': 'c', 'ñ': 'n',
  // Arabic letter variants that people type interchangeably.
  'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا',
  'ى': 'ي',
};

const String _trimChars = ' \t\r\n.,;:-\u2013\u2014()[]';

bool _ignorable(int r) =>
    (r >= 0x064B && r <= 0x065F) || // Arabic diacritics
    r == 0x0670 ||
    r == 0x0640 || // tatweel
    (r >= 0x200B && r <= 0x200F) || // zero-width and direction marks
    (r >= 0x202A && r <= 0x202E) ||
    (r >= 0x2066 && r <= 0x2069) ||
    r == 0xFEFF;

/// Lower-cases, removes accents / Arabic marks / invisible direction marks and
/// trims punctuation, so "Miércoles", "MIERCOLES" and " miercoles. " agree.
String normalizeLabel(String raw) {
  final b = StringBuffer();
  for (final r in raw.toLowerCase().runes) {
    if (_ignorable(r)) continue;
    final c = String.fromCharCode(r);
    b.write(_fold[c] ?? c);
  }
  var s = b.toString();
  var start = 0;
  var end = s.length;
  while (start < end && _trimChars.contains(s[start])) {
    start++;
  }
  while (end > start && _trimChars.contains(s[end - 1])) {
    end--;
  }
  s = s.substring(start, end);
  return s.split(RegExp(r'\s+')).join(' ');
}

final Map<String, int> _lookup = _buildLookup();

Map<String, int> _buildLookup() {
  final m = <String, int>{};
  void add(String label, int weekday) {
    m[normalizeLabel(label)] = weekday;
  }

  for (final names in weekdayNames.values) {
    for (var i = 0; i < 7; i++) {
      add(names[i], i + 1);
    }
  }
  for (final lists in _abbreviations.values) {
    for (var i = 0; i < 7; i++) {
      for (final a in lists[i]) {
        add(a, i + 1);
      }
    }
  }
  return m;
}

/// The weekday (1 = Monday ... 7 = Sunday) a header cell names, in any of the
/// four languages, or null when the text is not a weekday.
int? weekdayFromLabel(String raw) {
  final n = normalizeLabel(raw);
  if (n.isEmpty) return null;
  final direct = _lookup[n];
  if (direct != null) return direct;
  // "Monday 08/12" or "Lundi\n8": the first word names the day.
  final first = n.split(' ').first;
  return _lookup[first];
}
