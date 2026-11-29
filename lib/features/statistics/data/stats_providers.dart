import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../pomodoro/data/timer_config_controller.dart';
import '../../tasks/data/task_providers.dart';
import '../domain/stats_calculator.dart';
import 'stats_repository.dart';

final statsRepositoryProvider = Provider<StatsRepository>(
    (ref) => StatsRepository(ref.watch(appDatabaseProvider)));

final studyEntriesProvider = StreamProvider<List<StudyEntry>>(
    (ref) => ref.watch(statsRepositoryProvider).watchStudy());

final statsProvider = Provider<StatsData>((ref) {
  final entries =
      ref.watch(studyEntriesProvider).valueOrNull ?? const <StudyEntry>[];
  final tasks = ref.watch(tasksProvider).valueOrNull ?? const <TaskRow>[];
  final goal = ref.watch(timerConfigProvider).dailyGoalMinutes;
  final done = <DateTime>[
    for (final t in tasks)
      if (t.isCompleted && t.completedAt != null) t.completedAt!,
  ];
  return computeStats(
    sessions: entries,
    completedTaskTimes: done,
    goalMinutes: goal,
    now: DateTime.now(),
  );
});
