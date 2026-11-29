import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/sync_models.dart';
import 'sync_store.dart';

/// Backup to a JSON file chosen by the user, and restore by merging
/// (newer wins), so a restore never rolls your data back.
class BackupService {
  BackupService(this.store, this.prefs);

  final SyncStore store;
  final SharedPreferences prefs;

  Future<JsonMap> build() async {
    final settings = <String, String>{};
    for (final k in backupPrefKeys) {
      final v = prefs.getString(k);
      if (v != null) settings[k] = v;
    }
    return {
      'format': backupFormat,
      'version': backupVersion,
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'categories': await store.exportCategories(null),
      'tasks': await store.exportTasks(null),
      'countdowns': await store.exportCountdowns(null),
      'sessions': [for (final s in await store.exportSessions(0)) s.row],
      'prefs': settings,
    };
  }

  /// Returns the saved path, or null when the user cancelled.
  Future<String?> export() async {
    final text = const JsonEncoder.withIndent(' ').convert(await build());
    final bytes = Uint8List.fromList(utf8.encode(text));
    final name =
        'focus-backup-${DateFormat('yyyyMMdd-HHmm').format(DateTime.now())}.json';
    final mobile = Platform.isAndroid || Platform.isIOS;

    var path = await FilePicker.platform.saveFile(
      dialogTitle: name,
      fileName: name,
      type: FileType.custom,
      allowedExtensions: const ['json'],
      bytes: mobile ? bytes : null,
    );
    if (path == null) return null;
    if (!mobile) {
      if (!path.toLowerCase().endsWith('.json')) path = '$path.json';
      await File(path).writeAsBytes(bytes, flush: true);
    }
    return path;
  }

  /// Returns the number of items updated, or null when the user cancelled.
  /// Throws [BackupFormatException] for files that are not FOCUS backups.
  Future<int?> import() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    final path = res?.files.first.path;
    if (path == null) return null;
    final data = parseBackup(await File(path).readAsString());
    return restoreFrom(data);
  }

  Future<int> restoreFrom(JsonMap data) async {
    List<JsonMap> list(String key) => [
          for (final e in (data[key] as List? ?? const []))
            if (e is Map) Map<String, dynamic>.from(e),
        ];

    var n = 0;
    n += (await store.applyCategories(list('categories'))).length;
    n += (await store.applyTasks(list('tasks'))).length;
    n += (await store.applyCountdowns(list('countdowns'))).length;
    n += await store.applySessions(list('sessions'));

    final p = data['prefs'];
    if (p is Map) {
      for (final k in backupPrefKeys) {
        final v = p[k];
        if (v is String) await prefs.setString(k, v);
      }
    }
    return n;
  }
}
