import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/services/preferences_provider.dart';
import '../../pomodoro/data/timer_controller.dart';
import '../../tasks/data/task_providers.dart';
import '../../tasks/domain/task_draft.dart';
import '../domain/plan_models.dart';

const _key = 'planner_items';
const _uuid = Uuid();

/// Weekly plan. Items marked "auto" are turned into real tasks on their day
/// (when the app is open); the others are moved by hand.
class PlannerController extends Notifier<List<PlanItem>> {
  String _day = '';
  bool _running = false;

  @override
  List<PlanItem> build() {
    final raw = ref.read(sharedPreferencesProvider).getString(_key);
    final items = <PlanItem>[];
    if (raw != null) {
      try {
        for (final e in jsonDecode(raw) as List) {
          final it = PlanItem.tryFromJson(e);
          if (it != null) items.add(it);
        }
      } catch (_) {
        // Corrupted data: start with an empty plan.
      }
    }
    _day = dateKey(DateTime.now());

    final life = AppLifecycleListener(onResume: () => unawaited(runAuto()));
    ref.onDispose(life.dispose);
    // Detect midnight without creating another timer: the app clock already ticks.
    ref.listen<AsyncValue<int>>(timerClockProvider, (_, __) {
      final d = dateKey(DateTime.now());
      if (d != _day) {
        _day = d;
        unawaited(runAuto());
      }
    });
    Future.microtask(runAuto);
    return items;
  }

  Future<void> _save(List<PlanItem> items) async {
    state = items;
    await ref
        .read(sharedPreferencesProvider)
        .setString(_key, jsonEncode(items.map((e) => e.toJson()).toList()));
  }

  Future<void> upsert(PlanItem item) {
    final exists = state.any((x) => x.id == item.id);
    return _save(exists
        ? [for (final x in state) if (x.id == item.id) item else x]
        : [...state, item]);
  }

  PlanItem create({
    required String title,
    String description = '',
    required List<int> days,
    int? timeMin,
    int priority = 1,
    bool auto = false,
    bool enabled = true,
  }) =>
      PlanItem(
        id: _uuid.v4(),
        title: title,
        description: description,
        days: days,
        timeMin: timeMin,
        priority: priority,
        auto: auto,
        enabled: enabled,
      );

  Future<void> delete(String id) =>
      _save(state.where((x) => x.id != id).toList());

  Future<void> setEnabled(String id, bool v) => _save([
        for (final x in state) if (x.id == id) x.copyWith(enabled: v) else x,
      ]);

  /// Creates the task for [o] and remembers it. Returns false when it was
  /// already moved or the item no longer exists.
  Future<bool> transfer(PlanOccurrence o) async {
    PlanItem? cur;
    for (final x in state) {
      if (x.id == o.item.id) cur = x;
    }
    if (cur == null || cur.done.contains(o.key)) return false;

    final due = o.due;
    await ref.read(taskRepositoryProvider).saveTask(TaskDraft(
          title: cur.title,
          description: cur.description,
          priority: cur.priority,
          deadline: due,
          reminderAt: cur.timeMin == null ? null : due,
        ));

    final keys = [...cur.done, o.key]..sort();
    final kept = keys.length > 60 ? keys.sublist(keys.length - 60) : keys;
    await _save([
      for (final x in state) if (x.id == cur.id) x.copyWith(done: kept) else x,
    ]);
    return true;
  }

  /// Moves today's automatic items to the task list.
  Future<void> runAuto() async {
    if (_running) return;
    _running = true;
    try {
      for (final o in occurrencesFrom(state, DateTime.now(), days: 1)) {
        if (o.item.auto && !o.isDone) await transfer(o);
      }
    } catch (_) {
      // Will retry the next time the app resumes.
    } finally {
      _running = false;
    }
  }
}

final plannerProvider =
    NotifierProvider<PlannerController, List<PlanItem>>(PlannerController.new);
