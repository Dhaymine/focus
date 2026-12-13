import 'dart:ui' show Locale;

/// Arabic as used in Morocco: the existing Arabic translation and right to
/// left layout, but Western digits (0-9) and a week that starts on Monday.
const Locale arabicMorocco = Locale('ar', 'MA');

bool isMoroccanArabic(Locale locale) =>
    locale.languageCode == 'ar' && locale.countryCode == 'MA';

/// The text stored in the preferences for [locale]: `fr`, `ar`, `ar_MA`...
String localeToCode(Locale locale) =>
    locale.countryCode == null || locale.countryCode!.isEmpty
    ? locale.languageCode
    : '${locale.languageCode}_${locale.countryCode}';

/// Inverse of [localeToCode]; null for an empty value.
Locale? localeFromCode(String? code) {
  if (code == null || code.isEmpty) return null;
  final parts = code.split('_');
  if (parts.length > 1 && parts[1].isNotEmpty) {
    return Locale(parts[0], parts[1]);
  }
  return Locale(parts[0]);
}

/// True when [localeName] (`Locale.toString()`) asks for Western digits even
/// though its language normally uses Eastern Arabic ones.
bool usesWesternDigits(String localeName) =>
    localeName == 'ar_MA' || localeName.startsWith('ar_MA');

/// Replaces Eastern Arabic (٠-٩) and Persian (۰-۹) digits by 0-9.
String westernDigits(String text) {
  final out = StringBuffer();
  for (final unit in text.codeUnits) {
    if (unit >= 0x0660 && unit <= 0x0669) {
      out.writeCharCode(0x30 + unit - 0x0660);
    } else if (unit >= 0x06F0 && unit <= 0x06F9) {
      out.writeCharCode(0x30 + unit - 0x06F0);
    } else {
      out.writeCharCode(unit);
    }
  }
  return out.toString();
}

/// Month names of Moroccan Arabic, January to December. They differ from the
/// Mashriqi names `intl` provides for Arabic in six months.
const moroccanMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'ماي',
  'يونيو',
  'يوليوز',
  'غشت',
  'شتنبر',
  'أكتوبر',
  'نونبر',
  'دجنبر',
];

const _mashriqiToMoroccan = {
  'مايو': 'ماي',
  'يوليو': 'يوليوز',
  'أغسطس': 'غشت',
  'سبتمبر': 'شتنبر',
  'نوفمبر': 'نونبر',
  'ديسمبر': 'دجنبر',
};

final _arabicWord = RegExp(r'[\u0621-\u064A]+');

/// Replaces the six Mashriqi month names in an already formatted Arabic text
/// by their Moroccan spelling; every other word is left alone.
String moroccanMonthNames(String text) => text.replaceAllMapped(
  _arabicWord,
  (m) => _mashriqiToMoroccan[m[0]] ?? m[0]!,
);

/// Applies the regional conventions of the locale named [localeName] to a
/// date or number that was formatted by `intl`: for Moroccan Arabic, Western
/// digits and Moroccan month names. Every other locale (including ordinary
/// Arabic) is returned unchanged.
String localizeDigits(String localeName, String formatted) =>
    usesWesternDigits(localeName)
    ? moroccanMonthNames(westernDigits(formatted))
    : formatted;
