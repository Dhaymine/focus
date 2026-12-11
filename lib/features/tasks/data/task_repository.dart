import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show debugPrint, debugPrintStack;
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/services/notification_service.dart';
import '../domain/schedule_sync.dart';
import '../domain/task_draft.dart';

const _uuid = Uuid();

/// One timetable slot to create in bulk (see [TaskRepository.importScheduled]).
typedef ScheduledDraft = ({
  String title,
  DateTime start,
  DateTime end,
  int? color,
});

class TaskRepository {
  TaskRepository(this._db, this._notifications, this._reminderBody);

  final AppDatabase _db;
  final NotificationService _notifications;
  final String Function() _reminderBody;

  // ------------------------------------------------------------------ reads

  Stream<List<TaskRow>> watchTasks() =>
      (_db.select(_db.tasks)..where((t) => t.deletedAt.isNull())).watch();

  Stream<List<SubtaskRow>> watchSubtasks() => _db.select(_db.subtasks).watch();

  Stream<List<CategoryRow>> watchCategories() => (_db.select(_db.categories)
        ..where((c) => c.deletedAt.isNull())
        ..orderBy([(c) => OrderingTerm.asc(c.name)]))
      .watch();

  Future<TaskRow?> getTask(String id) =>
      (_db.select(_db.tasks)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<List<SubtaskRow>> getSubtasks(String taskId) =>
      (_db.select(_db.subtasks)
            ..where((s) => s.taskId.equals(taskId))
            ..orderBy([(s) => OrderingTerm.asc(s.sortOrder)]))
          .get();

  // ----------------------------------------------------------------- writes

  /// Creates or updates a task and replaces its subtasks. Returns the task id.
  /// For a task that is in the timetable, deadline and estimate edits are
  /// reflected in its slot (see [reconcileSchedule]).
  Future<String> saveTask(TaskDraft d) async {
    final now = DateTime.now();
    final id = d.id ?? _uuid.v4();

    await _db.transaction(() async {
      if (d.id == null) {
        await _db.into(_db.tasks).insert(TasksCompanion.insert(
              id: id,
              title: d.title,
              createdAt: now,
              updatedAt: now,
              description: Value(d.description),
              priority: Value(d.priority),
              categoryId: Value(d.categoryId),
              deadline: Value(d.deadline),
              reminderAt: Value(d.reminderAt),
              estimatedMinutes: Value(d.estimatedMinutes),
            ));
      } else {
        final old = await (_db.select(_db.tasks)
              ..where((t) => t.id.equals(id)))
            .getSingleOrNull();
        final u = old == null
            ? ScheduleUpdate(
                deadline: d.deadline, estimate: d.estimatedMinutes)
            : reconcileSchedule(
                oldStart: old.startAt,
                oldEnd: old.endAt,
                oldDeadline: old.deadline,
                oldEstimate: old.estimatedMinutes,
                newDeadline: d.deadline,
                newEstimate: d.estimatedMinutes,
              );
        await (_db.update(_db.tasks)..where((t) => t.id.equals(id)))
            .write(TasksCompanion(
          title: Value(d.title),
          description: Value(d.description),
          priority: Value(d.priority),
          categoryId: Value(d.categoryId),
          deadline: Value(u.deadline),
          reminderAt: Value(d.reminderAt),
          estimatedMinutes: Value(u.estimate),
          startAt: old == null
              ? const Value<DateTime?>.absent()
              : Value<DateTime?>(u.start),
          endAt: old == null
              ? const Value<DateTime?>.absent()
              : Value<DateTime?>(u.end),
          slotColor: old == null
              ? const Value<int?>.absent()
              : Value<int?>(u.scheduled ? old.slotColor : null),
          updatedAt: Value(now),
        ));
      }

      await (_db.delete(_db.subtasks)..where((s) => s.taskId.equals(id))).go();
      var order = 0;
      for (final s in d.subtasks) {
        await _db.into(_db.subtasks).insert(SubtasksCompanion.insert(
              id: s.id ?? _uuid.v4(),
              taskId: id,
              title: s.title,
              updatedAt: now,
              isCompleted: Value(s.done),
              sortOrder: Value(order),
            ));
        order++;
      }
    });

    final row = await getTask(id);
    if (row != null) {
      await _syncReminder(row, askPermission: d.reminderAt != null);
    }

    return id;
  }

  Future<void> toggleComplete(String id, bool done) async {
    final now = DateTime.now();
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id)))
        .write(TasksCompanion(
      isCompleted: Value(done),
      completedAt: Value(done ? now : null),
      updatedAt: Value(now),
    ));
    final row = await getTask(id);
    if (row != null) await _syncReminder(row);
  }

  /// Soft delete (kept as a tombstone for future synchronization).
  Future<void> deleteTask(String id) async {
    final now = DateTime.now();
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id)))
        .write(TasksCompanion(deletedAt: Value(now), updatedAt: Value(now)));
    await _notifications.cancelTaskReminder(id);
  }

  Future<String> addCategory(String name, int colorValue) async {
    final id = _uuid.v4();
    await _db.into(_db.categories).insert(CategoriesCompanion.insert(
          id: id,
          name: name,
          colorValue: colorValue,
          updatedAt: DateTime.now(),
        ));
    return id;
  }

  Future<void> deleteCategory(String id) async {
    final now = DateTime.now();
    await _db.transaction(() async {
      await (_db.update(_db.categories)..where((c) => c.id.equals(id)))
          .write(CategoriesCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
      ));
      await (_db.update(_db.tasks)..where((t) => t.categoryId.equals(id)))
          .write(TasksCompanion(
        categoryId: const Value<String?>(null),
        updatedAt: Value(now),
      ));
    });
  }

  // -------------------------------------------------------------- timetable

  /// A new task that is born inside the timetable (it is a normal task).
  Future<String> createScheduled({
    required String title,
    required DateTime start,
    required DateTime end,
    int? color,
    int priority = 1,
  }) async {
    final now = DateTime.now();
    final id = _uuid.v4();
    await _db.into(_db.tasks).insert(TasksCompanion.insert(
          id: id,
          title: title,
          createdAt: now,
          updatedAt: now,
          priority: Value(priority),
          deadline: Value(end),
          estimatedMinutes: Value(end.difference(start).inMinutes),
          startAt: Value(start),
          endAt: Value(end),
          slotColor: Value(color),
        ));
    return id;
  }

  /// Puts an existing task in the timetable (or moves it). The deadline
  /// becomes the end of the slot and the estimate its duration.
  Future<void> setSchedule(
    String id,
    DateTime start,
    DateTime end, {
    int? color,
    String? title,
  }) async {
    await (_db.update(_db.tasks)..where((t) => t.id.equals(id)))
        .write(TasksCompanion(
      title: title == null ? const Value<String>.absent() : Value(title),
      startAt: Value<DateTime?>(start),
      endAt: Value<DateTime?>(end),
      slotColor: Value<int?>(color),
      deadline: Value<DateTime?>(end),
      estimatedMinutes: Value<int?>(end.difference(start).inMinutes),
      updatedAt: Value(DateTime.now()),
    ));
    final row = await getTask(id);
    if (row != null) await _syncReminder(row);
  }

  /// Removes the task from the timetable. The task itself stays.
  Future<void> clearSchedule(String id) =>
      (_db.update(_db.tasks)..where((t) => t.id.equals(id))).write(
        TasksCompanion(
          startAt: const Value<DateTime?>(null),
          endAt: const Value<DateTime?>(null),
          slotColor: const Value<int?>(null),
          updatedAt: Value(DateTime.now()),
        ),
      );

  /// Copies every activity of the week starting at [weekStart] to the next
  /// week as new tasks. Returns how many were copied.
  Future<int> copyWeekForward(DateTime weekStart) async {
    final end = DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
    final rows = await (_db.select(_db.tasks)
          ..where((t) =>
              t.deletedAt.isNull() &
              t.startAt.isBiggerOrEqualValue(weekStart) &
              t.startAt.isSmallerThanValue(end)))
        .get();
    final now = DateTime.now();
    var n = 0;
    await _db.transaction(() async {
      for (final r in rows) {
        final s = r.startAt;
        final e = r.endAt;
        if (s == null || e == null) continue;
        final ns = DateTime(s.year, s.month, s.day + 7, s.hour, s.minute);
        final ne = ns.add(e.difference(s));
        await _db.into(_db.tasks).insert(TasksCompanion.insert(
              id: _uuid.v4(),
              title: r.title,
              createdAt: now,
              updatedAt: now,
              description: Value(r.description),
              priority: Value(r.priority),
              categoryId: Value(r.categoryId),
              deadline: Value(ne),
              estimatedMinutes: Value(ne.difference(ns).inMinutes),
              startAt: Value(ns),
              endAt: Value(ne),
              slotColor: Value(r.slotColor),
            ));
        n++;
      }
    });
    return n;
  }

  /// Creates many timetable slots at once, ALL OR NOTHING: if anything fails,
  /// nothing is written and nothing is unscheduled. Returns how many slots
  /// were created.
  ///
  /// With [replaceWeekStart], the activities already in the 7 days starting
  /// then are first taken out of the timetable, exactly like [clearSchedule]
  /// does: their tasks STAY, with every other field untouched; only start,
  /// end and slot color are cleared. They are found the way the timetable
  /// finds them (start and end set, start inside the week, task not deleted).
  Future<int> importScheduled(
    List<ScheduledDraft> drafts, {
    DateTime? replaceWeekStart,
  }) async {
    if (drafts.isEmpty) return 0;
    for (final d in drafts) {
      if (d.title.trim().isEmpty || !d.end.isAfter(d.start)) {
        throw ArgumentError('Invalid timetable slot: ${d.title} '
            '${d.start} - ${d.end}');
      }
    }
    return _db.transaction(() async {
      if (replaceWeekStart != null) {
        final end = DateTime(replaceWeekStart.year, replaceWeekStart.month,
            replaceWeekStart.day + 7);
        final rows = await (_db.select(_db.tasks)
              ..where((t) =>
                  t.deletedAt.isNull() &
                  t.startAt.isBiggerOrEqualValue(replaceWeekStart) &
                  t.startAt.isSmallerThanValue(end) &
                  t.endAt.isNotNull()))
            .get();
        for (final r in rows) {
          await clearSchedule(r.id);
        }
      }
      var n = 0;
      for (final d in drafts) {
        await createScheduled(
          title: d.title.trim(),
          start: d.start,
          end: d.end,
          color: d.color,
        );
        n++;
      }
      return n;
    });
  }

  // -------------------------------------------------------------- reminders

  /// Keeps the system notification in line with the stored task.
  ///
  /// This never throws: a reminder that cannot be scheduled (permission
  /// denied, battery rules, ...) must not make a save, a completion toggle or
  /// a timetable change look like it failed, because the data is already
  /// stored by the time this runs.
  Future<void> _syncReminder(TaskRow row, {bool askPermission = false}) async {
    try {
      final at = row.reminderAt;
      if (row.deletedAt != null ||
          row.isCompleted ||
          at == null ||
          !at.isAfter(DateTime.now())) {
        await _notifications.cancelTaskReminder(row.id);
        return;
      }
      if (askPermission) {
        await _notifications.requestPermissions(askExact: false);
      }
      await _notifications.scheduleTaskReminder(
        taskId: row.id,
        title: row.title,
        body: _reminderBody(),
        at: at,
      );
    } catch (error, stack) {
      debugPrint('FOCUS_REMINDER_SYNC_ERROR: $error');
      debugPrintStack(stackTrace: stack);
    }
  }
}
