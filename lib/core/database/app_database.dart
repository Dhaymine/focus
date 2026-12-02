import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
    tables: [Categories, Tasks, Subtasks, TimerSessions, Countdowns])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  AppDatabase.open() : super(_openConnection());

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          // A file written by a newer build must not block an older one
          // (drift reports downgrades through onUpgrade as well).
          if (from > to) return;
          if (from < 2) {
            await _ensureTable(m, 'countdowns', () => m.createTable(countdowns));
          }
          // Version 3 columns are added by beforeOpen when missing.
        },
        beforeOpen: (details) async {
          await _ensureTasksColumns();
        },
      );

  Future<bool> _tableExists(String name) async {
    final r = await customSelect(
      "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
      variables: [Variable.withString(name)],
    ).get();
    return r.isNotEmpty;
  }

  Future<void> _ensureTable(
      Migrator m, String name, Future<void> Function() create) async {
    if (!await _tableExists(name)) await create();
  }

  /// Adds any missing timetable columns. Safe to run on every start.
  Future<void> _ensureTasksColumns() async {
    if (!await _tableExists('tasks')) return;
    final rows = await customSelect('PRAGMA table_info(tasks)').get();
    final have = {for (final r in rows) r.read<String>('name')};
    Future<void> add(String col, String type) async {
      if (!have.contains(col)) {
        await customStatement('ALTER TABLE tasks ADD COLUMN $col $type NULL');
      }
    }

    await add('start_at', 'INTEGER');
    await add('end_at', 'INTEGER');
    await add('slot_color', 'INTEGER');
  }

  static QueryExecutor _openConnection() {
    return LazyDatabase(() async {
      final dir = await getApplicationSupportDirectory();
      final file = File(p.join(dir.path, 'focus.sqlite'));
      return NativeDatabase.createInBackground(file);
    });
  }
}
