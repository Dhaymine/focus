import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show debugPrint, debugPrintStack;
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/services/notification_service.dart';
import '../domain/countdown_draft.dart';

const _uuid = Uuid();

class CountdownRepository {
  CountdownRepository(this._db, this._notifications, this._body);

  final AppDatabase _db;
  final NotificationService _notifications;
  final String Function() _body;

  Stream<List<CountdownRow>> watchAll() => (_db.select(_db.countdowns)
        ..where((c) => c.deletedAt.isNull())
        ..orderBy([(c) => OrderingTerm.asc(c.targetAt)]))
      .watch();

  Future<CountdownRow?> getById(String id) => (_db.select(_db.countdowns)
        ..where((c) => c.id.equals(id)))
      .getSingleOrNull();

  Future<String> save(CountdownDraft d) async {
    final now = DateTime.now();
    final id = d.id ?? _uuid.v4();
    if (d.id == null) {
      await _db.into(_db.countdowns).insert(CountdownsCompanion.insert(
            id: id,
            title: d.title,
            targetAt: d.targetAt,
            updatedAt: now,
            colorValue: Value(d.colorValue),
            importance: Value(d.importance),
            isFavorite: Value(d.isFavorite),
            notifyEnabled: Value(d.notifyEnabled),
            backgroundPath: Value(d.backgroundPath),
          ));
    } else {
      await (_db.update(_db.countdowns)..where((c) => c.id.equals(id)))
          .write(CountdownsCompanion(
        title: Value(d.title),
        targetAt: Value(d.targetAt),
        colorValue: Value(d.colorValue),
        importance: Value(d.importance),
        isFavorite: Value(d.isFavorite),
        notifyEnabled: Value(d.notifyEnabled),
        backgroundPath: Value(d.backgroundPath),
        updatedAt: Value(now),
      ));
    }
    final row = await getById(id);
    if (row != null) await _syncNotification(row, ask: d.notifyEnabled);
    return id;
  }

  Future<void> setFavorite(String id, bool value) =>
      (_db.update(_db.countdowns)..where((c) => c.id.equals(id))).write(
        CountdownsCompanion(
          isFavorite: Value(value),
          updatedAt: Value(DateTime.now()),
        ),
      );

  /// Soft delete (tombstone for future synchronization).
  Future<void> delete(String id) async {
    final now = DateTime.now();
    await (_db.update(_db.countdowns)..where((c) => c.id.equals(id)))
        .write(CountdownsCompanion(deletedAt: Value(now), updatedAt: Value(now)));
    await _notifications.cancelTaskReminder('cd:$id');
  }

  /// Never throws: the event is already stored when this runs, so a
  /// notification problem must not make the save look like it failed.
  Future<void> _syncNotification(CountdownRow row, {bool ask = false}) async {
    try {
      if (row.deletedAt != null ||
          !row.notifyEnabled ||
          !row.targetAt.isAfter(DateTime.now())) {
        await _notifications.cancelTaskReminder('cd:${row.id}');
        return;
      }
      if (ask) await _notifications.requestPermissions(askExact: false);
      await _notifications.scheduleTaskReminder(
        taskId: 'cd:${row.id}',
        title: row.title,
        body: _body(),
        at: row.targetAt,
      );
    } catch (error, stack) {
      debugPrint('FOCUS_COUNTDOWN_NOTIFY_ERROR: $error');
      debugPrintStack(stackTrace: stack);
    }
  }
}
