import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../domain/sync_models.dart';

String _iso(DateTime d) => d.toUtc().toIso8601String();
String? _isoN(DateTime? d) => d == null ? null : _iso(d);
DateTime? _dt(Object? v) => v is String ? DateTime.parse(v).toLocal() : null;
int _secs(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;
int _int(Object? v, int def) => v is num ? v.toInt() : def;
bool _bool(Object? v, bool def) => v is bool ? v : def;

/// Converts local rows to and from the JSON shape used by Supabase and by
/// backup files. Newer-wins (last write wins) is decided by `updated_at`.
class SyncStore {
  SyncStore(this._db);

  final AppDatabase _db;

  // ---------------------------------------------------------------- export

  Future<List<JsonMap>> exportCategories(DateTime? since) async {
    final q = _db.select(_db.categories);
    if (since != null) q.where((c) => c.updatedAt.isBiggerThanValue(since));
    return [
      for (final r in await q.get())
        {
          'id': r.id,
          'name': r.name,
          'color_value': r.colorValue,
          'updated_at': _iso(r.updatedAt),
          'deleted_at': _isoN(r.deletedAt),
        },
    ];
  }

  Future<List<JsonMap>> exportTasks(DateTime? since) async {
    final q = _db.select(_db.tasks);
    if (since != null) q.where((t) => t.updatedAt.isBiggerThanValue(since));
    final tasks = await q.get();
    if (tasks.isEmpty) return const [];

    final byTask = <String, List<SubtaskRow>>{};
    for (final s in await _db.select(_db.subtasks).get()) {
      byTask.putIfAbsent(s.taskId, () => []).add(s);
    }
    return [
      for (final t in tasks)
        {
          'id': t.id,
          'title': t.title,
          'description': t.description,
          'priority': t.priority,
          'category_id': t.categoryId,
          'deadline': _isoN(t.deadline),
          'reminder_at': _isoN(t.reminderAt),
          'estimated_minutes': t.estimatedMinutes,
          'actual_seconds': t.actualSeconds,
          'is_completed': t.isCompleted,
          'completed_at': _isoN(t.completedAt),
          'created_at': _iso(t.createdAt),
          'updated_at': _iso(t.updatedAt),
          'deleted_at': _isoN(t.deletedAt),
          'subtasks': [
            for (final s in (byTask[t.id] ?? const <SubtaskRow>[])
              ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)))
              {
                'id': s.id,
                'title': s.title,
                'done': s.isCompleted,
                'order': s.sortOrder,
              },
          ],
        },
    ];
  }

  Future<List<JsonMap>> exportCountdowns(DateTime? since) async {
    final q = _db.select(_db.countdowns);
    if (since != null) q.where((c) => c.updatedAt.isBiggerThanValue(since));
    return [
      for (final c in await q.get())
        {
          'id': c.id,
          'title': c.title,
          'target_at': _iso(c.targetAt),
          'color_value': c.colorValue,
          'importance': c.importance,
          'is_favorite': c.isFavorite,
          'notify_enabled': c.notifyEnabled,
          'updated_at': _iso(c.updatedAt),
          'deleted_at': _isoN(c.deletedAt),
        },
    ];
  }

  /// Sessions with a local id greater than [afterId], oldest first.
  Future<List<({int localId, JsonMap row})>> exportSessions(
      int afterId) async {
    final q = _db.select(_db.timerSessions)
      ..where((s) => s.id.isBiggerThanValue(afterId))
      ..orderBy([(s) => OrderingTerm.asc(s.id)]);
    return [
      for (final s in await q.get())
        (
          localId: s.id,
          row: <String, dynamic>{
            'id': sessionKey(s.type, s.startMs, s.endMs),
            'type': s.type,
            'start_ms': s.startMs,
            'end_ms': s.endMs,
            'planned_ms': s.plannedMs,
            'actual_ms': s.actualMs,
            'completed': s.completed,
            'task_id': s.taskId,
          },
        ),
    ];
  }

  // ----------------------------------------------------------------- apply

  CategoriesCompanion? _categoryFrom(JsonMap m) {
    try {
      return CategoriesCompanion(
        id: Value(m['id'] as String),
        name: Value(m['name'] as String),
        colorValue: Value(_int(m['color_value'], 0xFF7C5CFF)),
        updatedAt: Value(_dt(m['updated_at'])!),
        deletedAt: Value(_dt(m['deleted_at'])),
      );
    } catch (_) {
      return null;
    }
  }

  TasksCompanion? _taskFrom(JsonMap m) {
    try {
      final est = m['estimated_minutes'];
      return TasksCompanion(
        id: Value(m['id'] as String),
        title: Value(m['title'] as String),
        description: Value((m['description'] as String?) ?? ''),
        priority: Value(_int(m['priority'], 1)),
        categoryId: Value(m['category_id'] as String?),
        deadline: Value(_dt(m['deadline'])),
        reminderAt: Value(_dt(m['reminder_at'])),
        estimatedMinutes: Value(est is num ? est.toInt() : null),
        actualSeconds: Value(_int(m['actual_seconds'], 0)),
        isCompleted: Value(_bool(m['is_completed'], false)),
        completedAt: Value(_dt(m['completed_at'])),
        createdAt: Value(_dt(m['created_at']) ?? DateTime.now()),
        updatedAt: Value(_dt(m['updated_at'])!),
        deletedAt: Value(_dt(m['deleted_at'])),
      );
    } catch (_) {
      return null;
    }
  }

  CountdownsCompanion? _countdownFrom(JsonMap m, String? localBackground) {
    try {
      return CountdownsCompanion(
        id: Value(m['id'] as String),
        title: Value(m['title'] as String),
        targetAt: Value(_dt(m['target_at'])!),
        colorValue: Value(_int(m['color_value'], 0xFF7C5CFF)),
        importance: Value(_int(m['importance'], 1)),
        isFavorite: Value(_bool(m['is_favorite'], false)),
        notifyEnabled: Value(_bool(m['notify_enabled'], true)),
        // Photos are device specific and never synced.
        backgroundPath: Value(localBackground),
        updatedAt: Value(_dt(m['updated_at'])!),
        deletedAt: Value(_dt(m['deleted_at'])),
      );
    } catch (_) {
      return null;
    }
  }

  /// Applies rows that are newer than the local ones. Returns applied ids.
  Future<Set<String>> applyCategories(List<JsonMap> rows) async {
    final applied = <String>{};
    await _db.transaction(() async {
      for (final m in rows) {
        final comp = _categoryFrom(m);
        if (comp == null) continue;
        final id = comp.id.value;
        final local = await (_db.select(_db.categories)
              ..where((c) => c.id.equals(id)))
            .getSingleOrNull();
        if (local != null &&
            _secs(comp.updatedAt.value) <= _secs(local.updatedAt)) {
          continue;
        }
        await _db.into(_db.categories).insertOnConflictUpdate(comp);
        applied.add(id);
      }
    });
    return applied;
  }

  Future<Set<String>> applyTasks(List<JsonMap> rows) async {
    final applied = <String>{};
    await _db.transaction(() async {
      for (final m in rows) {
        final comp = _taskFrom(m);
        if (comp == null) continue;
        final id = comp.id.value;
        final updated = comp.updatedAt.value;
        final local = await (_db.select(_db.tasks)
              ..where((t) => t.id.equals(id)))
            .getSingleOrNull();
        if (local != null && _secs(updated) <= _secs(local.updatedAt)) {
          continue;
        }
        await _db.into(_db.tasks).insertOnConflictUpdate(comp);

        await (_db.delete(_db.subtasks)..where((s) => s.taskId.equals(id)))
            .go();
        final subs = m['subtasks'];
        if (subs is List) {
          for (var i = 0; i < subs.length; i++) {
            try {
              final s = subs[i] as Map;
              await _db.into(_db.subtasks).insert(SubtasksCompanion.insert(
                    id: s['id'] as String,
                    taskId: id,
                    title: s['title'] as String,
                    updatedAt: updated,
                    isCompleted: Value(s['done'] == true),
                    sortOrder: Value(_int(s['order'], i)),
                  ));
            } catch (_) {
              continue;
            }
          }
        }
        applied.add(id);
      }
    });
    return applied;
  }

  Future<Set<String>> applyCountdowns(List<JsonMap> rows) async {
    final applied = <String>{};
    await _db.transaction(() async {
      for (final m in rows) {
        final rawId = m['id'];
        if (rawId is! String) continue;
        final local = await (_db.select(_db.countdowns)
              ..where((c) => c.id.equals(rawId)))
            .getSingleOrNull();
        final comp = _countdownFrom(m, local?.backgroundPath);
        if (comp == null) continue;
        if (local != null &&
            _secs(comp.updatedAt.value) <= _secs(local.updatedAt)) {
          continue;
        }
        await _db.into(_db.countdowns).insertOnConflictUpdate(comp);
        applied.add(rawId);
      }
    });
    return applied;
  }

  /// Inserts sessions that do not exist yet. Returns how many were added.
  Future<int> applySessions(List<JsonMap> rows) async {
    var added = 0;
    await _db.transaction(() async {
      for (final m in rows) {
        try {
          final type = m['type'] as String;
          final start = (m['start_ms'] as num).toInt();
          final end = (m['end_ms'] as num).toInt();
          final exists = await (_db.select(_db.timerSessions)
                ..where((s) =>
                    s.type.equals(type) &
                    s.startMs.equals(start) &
                    s.endMs.equals(end)))
              .get();
          if (exists.isNotEmpty) continue;
          await _db.into(_db.timerSessions).insert(
                TimerSessionsCompanion.insert(
                  type: type,
                  startMs: start,
                  endMs: end,
                  plannedMs: (m['planned_ms'] as num).toInt(),
                  actualMs: (m['actual_ms'] as num).toInt(),
                  completed: m['completed'] == true,
                  taskId: Value(m['task_id'] as String?),
                ),
              );
          added++;
        } catch (_) {
          continue;
        }
      }
    });
    return added;
  }
}
