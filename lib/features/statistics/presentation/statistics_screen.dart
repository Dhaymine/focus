import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../core/localization/regional.dart';
import '../../../core/localization/ui_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/page_body.dart';
import '../../../shared/widgets/responsive_grid.dart';
import '../../../shared/widgets/stat_tile.dart';
import '../../../shared/widgets/underline_tabs.dart';
import '../../pomodoro/data/timer_config_controller.dart';
import '../../tasks/data/task_providers.dart';
import '../../tasks/presentation/task_style.dart' show formatMinutes;
import '../data/stats_providers.dart';
import '../domain/stats_calculator.dart';

class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({super.key});

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  int _range = 7;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final locale = Localizations.localeOf(context).toString();

    final stats = ref.watch(statsProvider);
    final goal = ref.watch(timerConfigProvider).dailyGoalMinutes;
    final entries =
        ref.watch(studyEntriesProvider).valueOrNull ?? const <StudyEntry>[];
    final tasks = ref.watch(tasksProvider).valueOrNull ?? const <TaskRow>[];
    final titles = {for (final t in tasks) t.id: t.title};

    String hm(int ms) => l10n.durationHm(ms ~/ 3600000, (ms ~/ 60000) % 60);

    final from = stats.days.length - _range;
    final days = stats.days.sublist(from);
    final study = stats.studyMinutes.sublist(from);
    final doneTasks = stats.tasksPerDay.sublist(from);

    Widget title(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final recent = entries.take(30).toList();

    Widget studyCard({required bool withNote}) => AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title(l10n.chartStudyTitle),
              _DayBarChart(
                days: days,
                values: study,
                color: context.palette.selected,
                goal: goal.toDouble(),
                // Stored values stay in minutes; only the display is h + min.
                tooltip: (v) => formatMinutes(l10n, v.round()),
                goalLabel: (v) => formatMinutes(l10n, v.round()),
                locale: locale,
              ),
              if (withNote) ...[
              const SizedBox(height: 8),
              Text(
                l10n.statsGoalNote,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
              ],
            ],
          ),
        );

    final tasksCard = AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title(l10n.chartTasksTitle),
              _DayBarChart(
                days: days,
                values: doneTasks,
                color: context.palette.primary,
                tooltip: (v) => l10n.tasksCountLabel(v.round()),
                locale: locale,
              ),
            ],
          ),
        );

    return PageBody(
      scaleText: true,
      children: [
        ResponsiveGrid(
          balanced: true,
          minItemWidth: 190,
          children: [
            StatTile(
              icon: Icons.timer_rounded,
              label: l10n.statsTotalStudy,
              value: hm(stats.totalMs),
            ),
            StatTile(
              icon: Icons.today_rounded,
              label: l10n.statsToday,
              value: hm(stats.todayMs),
            ),
            StatTile(
              icon: Icons.date_range_rounded,
              label: l10n.statsLast7,
              value: hm(stats.last7Ms),
            ),
            StatTile(
              icon: Icons.calendar_month_rounded,
              label: l10n.statsLast30,
              value: hm(stats.last30Ms),
            ),
            StatTile(
              icon: Icons.repeat_rounded,
              label: l10n.statsPomodoros,
              value: '${stats.pomodoros}',
            ),
            StatTile(
              icon: Icons.task_alt_rounded,
              label: l10n.statsTasksDone,
              value: '${stats.tasksCompleted}',
            ),
            StatTile(
              icon: Icons.local_fire_department_rounded,
              label: l10n.statsStreak,
              value: l10n.daysShort(stats.currentStreak),
            ),
            StatTile(
              icon: Icons.emoji_events_rounded,
              label: l10n.statsBestStreak,
              value: l10n.daysShort(stats.bestStreak),
            ),
            StatTile(
              icon: Icons.hourglass_bottom_rounded,
              label: l10n.statsLongest,
              value: hm(stats.longestMs),
            ),
            StatTile(
              icon: Icons.flag_rounded,
              label: l10n.statsGoalDays,
              value: '${stats.goalDays}/30',
            ),
          ],
        ),
        const SizedBox(height: 16),
        // One selector for both charts below: it sits beside their shared
        // section heading and drops under it when the width is short.
        _ChartsHeader(
          heading: UiStrings.of(context).t('statsTrends'),
          range: _range,
          label7: l10n.range7,
          label30: l10n.range30,
          onChanged: (v) => setState(() => _range = v),
        ),
        const SizedBox(height: 16),
        if (DesktopLayout.isWide(context)) ...[
          // Wide windows: the two charts side by side with the same structure
          // and height; the goal note moves below them.
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: studyCard(withNote: false)),
              const SizedBox(width: 16),
              Expanded(child: tasksCard),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            l10n.statsGoalNote,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ] else ...[
          studyCard(withNote: true),
          const SizedBox(height: 16),
          tasksCard,
        ],
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title(l10n.statsHistory),
              if (recent.isEmpty)
                Text(
                  l10n.noSessions,
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
              for (final e in recent)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    e.completed
                        ? Icons.check_circle_rounded
                        : Icons.timelapse_rounded,
                    color: e.completed ? theme.colorScheme.primary : muted,
                  ),
                  title: Text(
                    formatMinutes(
                      l10n,
                      math.max(1, (e.actualMs / 60000).round()),
                    ),
                  ),
                  subtitle: Text(
                    [
                      localizeDigits(
                        locale,
                        DateFormat.MMMd(locale).add_Hm().format(
                          DateTime.fromMillisecondsSinceEpoch(e.endMs),
                        ),
                      ),
                      e.completed ? l10n.sessionCompleted : l10n.sessionPartial,
                      if (e.taskId != null && titles[e.taskId] != null)
                        titles[e.taskId]!,
                    ].join(' · '),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// Section heading for the two day charts with the 7 / 30 day selector under
/// it. The selector is the same [UnderlineTabs] used by the Tasks screen, so
/// both screens share one look (and the tabs scroll instead of clipping when
/// the width is very small).
class _ChartsHeader extends StatelessWidget {
  const _ChartsHeader({
    required this.heading,
    required this.range,
    required this.label7,
    required this.label30,
    required this.onChanged,
  });

  final String heading;
  final int range;
  final String label7;
  final String label30;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          heading,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        UnderlineTabs<int>(
          key: const ValueKey('stats-range-tabs'),
          items: [(7, label7), (30, label30)],
          value: range,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _DayBarChart extends StatelessWidget {
  const _DayBarChart({
    required this.days,
    required this.values,
    required this.color,
    required this.tooltip,
    required this.locale,
    this.goal,
    this.goalLabel,
  });

  final List<DateTime> days;
  final List<double> values;
  final Color color;
  final double? goal;
  final String Function(double value) tooltip;

  /// Text shown on the dashed goal line (null: no label).
  final String Function(double value)? goalLabel;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);

    final maxValue = values.fold<double>(0, math.max);
    final top = math.max(maxValue, goal ?? 0);
    final maxY = top <= 0 ? 1.0 : top * 1.2;
    final weekly = days.length <= 7;
    final interval = weekly ? 1 : 5;

    // Sizes follow the width the card actually gets, so the chart stays
    // readable when the sidebar is resized or hidden.
    return LayoutBuilder(
      builder: (context, constraints) {
        final chartWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 400.0;
        final chartHeight = (chartWidth * 0.45).clamp(
          180.0,
          280.0 * ContentScale.of(context),
        );
        final barWidth = (chartWidth / days.length * 0.55).clamp(
          weekly ? 10.0 : 4.0,
          weekly ? 28.0 : 14.0,
        );
        return SizedBox(
          height: chartHeight,
          child: BarChart(
            BarChartData(
              maxY: maxY,
              minY: 0,
              alignment: BarChartAlignment.spaceAround,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (v) => FlLine(
                  color: muted.withValues(alpha: 0.15),
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 30,
                    interval: 1,
                    getTitlesWidget: (value, meta) {
                      final i = value.toInt();
                      if (i < 0 ||
                          i >= days.length ||
                          (days.length - 1 - i) % interval != 0) {
                        return const SizedBox.shrink();
                      }
                      final d = days[i];
                      final label = weekly
                          ? DateFormat.E(locale).format(d)
                          : '${d.day}';
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          label,
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                      );
                    },
                  ),
                ),
              ),
              extraLinesData: goal == null
                  ? null
                  : ExtraLinesData(
                      horizontalLines: [
                        HorizontalLine(
                          y: goal!,
                          color: context.palette.primary.withValues(alpha: 0.9),
                          strokeWidth: 1.5,
                          dashArray: [6, 4],
                          label: goalLabel == null
                              ? null
                              : HorizontalLineLabel(
                                  show: true,
                                  alignment: Alignment.topRight,
                                  padding: const EdgeInsets.only(bottom: 2),
                                  style: TextStyle(fontSize: 10, color: muted),
                                  labelResolver: (line) => goalLabel!(line.y),
                                ),
                        ),
                      ],
                    ),
              barTouchData: BarTouchData(
                enabled: true,
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final d = days[group.x];
                    return BarTooltipItem(
                      '${localizeDigits(locale, DateFormat.MMMd(locale).format(d))}\n${tooltip(rod.toY)}',
                      const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    );
                  },
                ),
              ),
              barGroups: [
                for (var i = 0; i < values.length; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: values[i],
                        width: barWidth,
                        color: color,
                        borderRadius: BorderRadius.circular(4),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: maxY,
                          color: muted.withValues(alpha: 0.08),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
