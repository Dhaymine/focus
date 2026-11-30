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
          if (from < 2) {
            await m.createTable(countdowns);
          }
          if (from < 3) {
            await m.addColumn(tasks, tasks.startAt);
            await m.addColumn(tasks, tasks.endAt);
            await m.addColumn(tasks, tasks.slotColor);
          }
        },
      );

  static QueryExecutor _openConnection() {
    return LazyDatabase(() async {
      final dir = await getApplicationSupportDirectory();
      final file = File(p.join(dir.path, 'focus.sqlite'));
      return NativeDatabase.createInBackground(file);
    });
  }
}
