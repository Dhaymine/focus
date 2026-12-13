import 'dart:convert';

typedef JsonMap = Map<String, dynamic>;

/// Stable id of a timer session, identical on every device.
String sessionKey(String type, int startMs, int endMs) =>
    '$type-$startMs-$endMs';

const backupFormat = 'focus-backup';
const backupVersion = 1;

/// SharedPreferences keys included in a backup file.
const backupPrefKeys = [
  'timer_config',
  'app_theme_mode',
  'app_locale',
  'app_palette',
  'ambient_volumes',
];

class BackupFormatException implements Exception {
  const BackupFormatException(this.message);

  final String message;

  @override
  String toString() => 'BackupFormatException: $message';
}

/// Validates and decodes a backup file's text.
JsonMap parseBackup(String raw) {
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } catch (_) {
    throw const BackupFormatException('not json');
  }
  if (decoded is! Map<String, dynamic> || decoded['format'] != backupFormat) {
    throw const BackupFormatException('wrong format');
  }
  final v = decoded['version'];
  if (v is! num || v > backupVersion) {
    throw const BackupFormatException('unsupported version');
  }
  return decoded;
}

class SyncSummary {
  const SyncSummary({required this.pulled, required this.pushed});

  final int pulled;
  final int pushed;
}
