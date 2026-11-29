import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

import '../../features/countdown/data/countdown_providers.dart';
import '../../features/pomodoro/data/timer_controller.dart';
import '../../features/pomodoro/domain/timer_snapshot.dart';
import '../../features/pomodoro/presentation/segment_labels.dart';
import '../../features/tasks/data/task_providers.dart';
import '../../features/tasks/domain/task_filters.dart';
import '../database/app_database.dart';
import '../localization/current_l10n.dart';
import 'app_settings.dart';

const _countdownWidget = 'com.focus.widgets.CountdownWidgetProvider';
const _pomodoroWidget = 'com.focus.widgets.PomodoroWidgetProvider';
const _tasksWidget = 'com.focus.widgets.TasksWidgetProvider';

/// Pushes app data to the Android home-screen widgets (no-op elsewhere).
final widgetSyncProvider = Provider<void>((ref) {
  if (!Platform.isAndroid) return;

  Timer? debounce;
  ref.onDispose(() => debounce?.cancel());

  void schedule() {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 600), () => _push(ref));
  }

  ref.listen(countdownsProvider, (_, __) => schedule());
  ref.listen(tasksProvider, (_, __) => schedule());
  ref.listen(localeProvider, (_, __) => schedule());
  ref.listen(
    timerControllerProvider
        .select((s) => (s.status, s.segmentIndex, s.segmentEndsAtMs)),
    (_, __) => schedule(),
  );
  schedule();
});

Future<void> _push(Ref ref) async {
  try {
    final l10n = currentL10n(ref);
    final now = DateTime.now();

    // Countdown: nearest future event.
    final events = ref.read(countdownsProvider).valueOrNull ?? const <CountdownRow>[];
    final upcoming = events.where((c) => c.targetAt.isAfter(now)).toList()
      ..sort((a, b) => a.targetAt.compareTo(b.targetAt));
    final next = upcoming.isEmpty ? null : upcoming.first;

    // Pomodoro.
    final snap = ref.read(timerControllerProvider);
    String pomoMain;
    var pomoSub = '';
    switch (snap.status) {
      case TimerStatus.running:
        final end = DateTime.fromMillisecondsSinceEpoch(snap.segmentEndsAtMs);
        pomoMain = l10n.widgetEndsAt(DateFormat.Hm().format(end));
        pomoSub = segmentName(l10n, snap.segment.type);
      case TimerStatus.paused:
        pomoMain = statusText(l10n, snap);
        pomoSub = segmentName(l10n, snap.segment.type);
      case TimerStatus.idle:
        pomoMain = l10n.statusIdle;
    }

    // Tasks.
    final tasks = ref.read(tasksProvider).valueOrNull ?? const <TaskRow>[];
    final pending = tasks.where((t) => !t.isCompleted).toList();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final due = pending
        .where((t) => t.deadline != null && t.deadline!.isBefore(tomorrow))
        .toList();
    final source = List<TaskRow>.of(due.isNotEmpty ? due : pending);
    sortTasks(source, completed: false);
    final lines = source.take(3).map((t) => '• ${t.title}').join('\n');

    Future<void> save(String key, String value) =>
        HomeWidget.saveWidgetData<String>(key, value);

    await save('cd_header', l10n.navCountdown);
    await save('cd_title', next?.title ?? '');
    await save('cd_target', next == null ? '' : '${next.targetAt.millisecondsSinceEpoch}');
    await save('cd_empty', l10n.noUpcomingEvents);
    await save('cd_days', l10n.unitDays);
    await save('cd_hours', l10n.unitHours);
    await save('cd_mins', l10n.unitMinutes);

    await save('pomo_header', l10n.navFocus);
    await save('pomo_main', pomoMain);
    await save('pomo_sub', pomoSub);

    await save('tasks_header', l10n.dueToday);
    await save('tasks_main', '${due.length}');
    await save('tasks_sub', lines);

    await HomeWidget.updateWidget(qualifiedAndroidName: _countdownWidget);
    await HomeWidget.updateWidget(qualifiedAndroidName: _pomodoroWidget);
    await HomeWidget.updateWidget(qualifiedAndroidName: _tasksWidget);
  } catch (_) {
    // Widgets are optional; never break the app because of them.
  }
}
