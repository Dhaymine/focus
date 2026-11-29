import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:focus/features/sync/domain/sync_models.dart';

void main() {
  test('session key is stable and unique per segment', () {
    expect(sessionKey('study', 1000, 2000), 'study-1000-2000');
    expect(sessionKey('study', 1000, 2000),
        isNot(sessionKey('shortBreak', 1000, 2000)));
  });

  test('parseBackup accepts a valid backup', () {
    final raw = jsonEncode({
      'format': backupFormat,
      'version': backupVersion,
      'tasks': [],
    });
    expect(parseBackup(raw)['version'], backupVersion);
  });

  test('parseBackup rejects text that is not json', () {
    expect(() => parseBackup('hello'),
        throwsA(isA<BackupFormatException>()));
  });

  test('parseBackup rejects another format', () {
    expect(() => parseBackup(jsonEncode({'format': 'other', 'version': 1})),
        throwsA(isA<BackupFormatException>()));
  });

  test('parseBackup rejects a newer version', () {
    final raw = jsonEncode({
      'format': backupFormat,
      'version': backupVersion + 1,
    });
    expect(() => parseBackup(raw), throwsA(isA<BackupFormatException>()));
  });
}
