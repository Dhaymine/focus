import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/generated/app_localizations.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/flat_progress_bar.dart';
import '../../../shared/widgets/page_body.dart';
import '../../../shared/widgets/progress_ring.dart';
import '../../../shared/widgets/responsive_grid.dart';
import '../../../shared/widgets/stat_tile.dart';
import '../../countdown/data/countdown_providers.dart';
import '../../countdown/domain/countdown_math.dart';
import '../../pomodoro/data/history_repository.dart';
import '../../pomodoro/data/timer_config_controller.dart';
import '../../pomodoro/data/timer_controller.dart';
import '../../pomodoro/domain/timer_snapshot.dart';
import '../../pomodoro/presentation/segment_labels.dart';
import '../../tasks/data/task_providers.dart';
import 'home_date.dart';

/// Dashboard. Study time, focus status, tasks and events are all live.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);

    final snap = ref.watch(timerControllerProvider);
    final studyMs = ref.watch(todayStudyMsProvider).valueOrNull ?? 0;
    final goalMin = ref.watch(timerConfigProvider).dailyGoalMinutes;
    final completedToday = ref.watch(completedTodayCountProvider);
    final dueToday = ref.watch(dueTodayCountProvider);
    final upcoming = ref.watch(upcomingCountdownsProvider);

    final studyMin = studyMs ~/ 60000;
    final double progress = goalMin <= 0
        ? 0.0
        : (studyMin / goalMin).clamp(0.0, 1.0);

    final idle = snap.status == TimerStatus.idle;
    final statusLine = idle
        ? statusText(l10n, snap)
        : '${statusText(l10n, snap)} · ${segmentName(l10n, snap.segment.type)}';

    final wide = DesktopLayout.isWide(context);
    Widget ringRow(double ring) => Row(
                    children: [
                      ProgressRing(
                        value: progress,
                        size: ring,
                        strokeWidth: ring * 0.11,
                        child: Text(
                          '${(progress * 100).round()}%',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.dailyGoal,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              l10n.goalOf(
                                l10n.durationHm(goalMin ~/ 60, goalMin % 60),
                              ),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );

    return PageBody(
      scaleText: true,
      children: [
        const HomeDate(),
        const SizedBox(height: 20),
        ResponsiveGrid(
          // Wide windows: equal-height rows (no LayoutBuilder in the cards).
          balanced: wide,
          maxItemWidth: 900,
          minItemWidth: 320,
          children: [
            AppCard(
              child: wide
                  ? Builder(
                      builder: (context) =>
                          ringRow(110 * ContentScale.of(context)),
                    )
                  : LayoutBuilder(
                      builder: (context, c) {
                        // The ring follows the card width (never wider than
                        // 40%) so it is drawn whole and the text keeps room.
                        final ring = c.maxWidth.isFinite
                            ? (c.maxWidth * 0.4).clamp(72.0, 110.0)
                            : 110.0;
                        return ringRow(ring);
                      },
                    ),
            ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.focusStatus,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    statusLine,
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () {
                      if (idle) {
                        ref.read(timerControllerProvider.notifier).start();
                      }
                      context.go('/focus');
                    },
                    icon: Icon(
                      idle ? Icons.play_arrow_rounded : Icons.timer_rounded,
                    ),
                    label: Text(
                      idle ? l10n.quickStartPomodoro : l10n.openTimer,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ResponsiveGrid(
          balanced: wide,
          maxItemWidth: 460,
          minItemWidth: 200,
          children: [
            StatTile(
              icon: Icons.schedule_rounded,
              label: l10n.studyTime,
              value: l10n.durationHm(studyMin ~/ 60, studyMin % 60),
            ),
            StatTile(
              icon: Icons.task_alt_rounded,
              label: l10n.completedTasks,
              value: '$completedToday',
            ),
            StatTile(
              icon: Icons.today_rounded,
              label: l10n.dueToday,
              value: '$dueToday',
            ),
            StatTile(
              icon: Icons.event_available_rounded,
              label: l10n.upcomingEvents,
              value: '${upcoming.length}',
            ),
          ],
        ),
        const SizedBox(height: 16),
        ResponsiveGrid(
          balanced: wide,
          maxItemWidth: 900,
          minItemWidth: 320,
          children: [
            AppCard(
              onTap: () => context.go('/countdown'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.upcomingEvents,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (upcoming.isEmpty)
                    Text(
                      l10n.noUpcomingEvents,
                      style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                    ),
                  for (final e in upcoming.take(3))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: Color(e.colorValue),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              e.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            () {
                              final r = remainingUntil(
                                e.targetAt,
                                DateTime.now(),
                              );
                              return '${r.days} ${l10n.unitDays} ${r.hours} ${l10n.unitHours}';
                            }(),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.dailyProgress,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FlatProgressBar(value: progress, height: 10),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
