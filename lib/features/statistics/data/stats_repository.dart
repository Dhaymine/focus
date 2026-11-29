import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/stats_calculator.dart';

class StatsRepository {
  StatsRepository(this._db);

  final AppDatabase _db;

  /// All study segments, newest first.
  Stream<List<StudyEntry>> watchStudy() {
    final query = _db.select(_db.timerSessions)
      ..where((s) => s.type.equals('study'))
      ..orderBy([(s) => OrderingTerm.desc(s.endMs)]);
    return query.watch().map((rows) => [
          for (final r in rows)
            StudyEntry(
              startMs: r.startMs,
              endMs: r.endMs,
              actualMs: r.actualMs,
              completed: r.completed,
              taskId: r.taskId,
            ),
        ]);
  }
}
