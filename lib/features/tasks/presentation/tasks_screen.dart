import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/responsive.dart';
import '../../../core/database/app_database.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/add_action_button.dart';
import '../../../shared/widgets/subtle_choice_chip.dart';
import '../../../shared/widgets/underline_tabs.dart';
import '../data/task_providers.dart';
import '../domain/task_filters.dart';
import 'task_card.dart';

class TasksScreen extends ConsumerStatefulWidget {
  const TasksScreen({super.key});

  @override
  ConsumerState<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends ConsumerState<TasksScreen> {
  TaskView _view = TaskView.all;
  bool _completed = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);

    final tasks = ref.watch(tasksProvider).valueOrNull ?? const <TaskRow>[];
    final subs =
        ref.watch(subtasksProvider).valueOrNull ?? const <SubtaskRow>[];
    final cats =
        ref.watch(categoriesProvider).valueOrNull ?? const <CategoryRow>[];

    final subsByTask = <String, List<SubtaskRow>>{};
    for (final s in subs) {
      subsByTask.putIfAbsent(s.taskId, () => []).add(s);
    }
    final catById = {for (final c in cats) c.id: c};
    final visible = filterTasks(
      tasks,
      view: _view,
      completed: _completed,
      now: DateTime.now(),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: AddActionButton(
        label: l10n.addTask,
        onPressed: () => context.push('/task-editor'),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: DesktopLayout.maxContentWidth(context, 900, wide: 1300),
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
            children: [
              UnderlineTabs<TaskView>(
                items: [
                  (TaskView.today, l10n.viewToday),
                  (TaskView.week, l10n.viewWeek),
                  (TaskView.all, l10n.viewAll),
                ],
                value: _view,
                onChanged: (v) => setState(() => _view = v),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SubtleChoiceChip(
                    label: l10n.filterPending,
                    selected: !_completed,
                    onSelected: () => setState(() => _completed = false),
                  ),
                  SubtleChoiceChip(
                    label: l10n.filterCompleted,
                    selected: _completed,
                    onSelected: () => setState(() => _completed = true),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Column(
                    children: [
                      Icon(Icons.task_alt_rounded, size: 48, color: muted),
                      const SizedBox(height: 12),
                      Text(
                        l10n.noTasks,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.noTasksHint,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              for (final t in visible)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TaskCard(
                    key: ValueKey(t.id),
                    task: t,
                    subtasks: subsByTask[t.id] ?? const <SubtaskRow>[],
                    category: catById[t.categoryId],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
