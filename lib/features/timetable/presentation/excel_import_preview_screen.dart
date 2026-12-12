import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../core/database/app_database.dart';
import '../../../core/localization/regional.dart';
import '../../../core/localization/ui_strings.dart';
import '../../tasks/data/task_providers.dart';
import '../../tasks/data/task_repository.dart';
import '../domain/excel_import_models.dart';
import '../domain/excel_import_plan.dart';
import '../domain/timetable_models.dart';
import 'import_messages.dart';
import 'slot_style.dart';

/// What the preview returns when the user went through with the import.
class ImportOutcome {
  const ImportOutcome(this.week, this.count);

  /// The week (0 = this week) the activities were put in, so the timetable
  /// can show it.
  final int week;
  final int count;
}

/// "08:00–10:20" from the minutes read from the file (not from the dates, so a
/// daylight-saving change can never shift what is shown).
String _timeSpan(PlannedActivity a) =>
    '${fmtMin(a.source.startMin)}\u2013${fmtMin(a.source.endMin)}';

/// The activities of [tasks] that the timetable shows in the week starting at
/// [weekStart]: the same rule the grid uses.
List<ExistingSlot> existingSlotsInWeek(
  List<TaskRow> tasks,
  DateTime weekStart,
) {
  final weekEnd = DateTime(weekStart.year, weekStart.month, weekStart.day + 7);
  final out = <ExistingSlot>[];
  for (final t in tasks) {
    final s = t.startAt;
    final e = t.endAt;
    if (s == null || e == null) continue;
    if (s.isBefore(weekStart) || !s.isBefore(weekEnd)) continue;
    out.add(ExistingSlot(id: t.id, title: t.title, start: s, end: e));
  }
  return out;
}

/// The preview, drawn from its inputs only (no database, no providers).
class ExcelImportPreviewView extends StatelessWidget {
  const ExcelImportPreviewView({
    super.key,
    required this.fileName,
    required this.result,
    required this.plan,
    required this.weekDays,
    required this.onPrevWeek,
    required this.onNextWeek,
    required this.onThisWeek,
    required this.onMode,
    required this.onConfirm,
    required this.onCancel,
    this.busy = false,
    this.saveFailed = false,
  });

  final String fileName;
  final ExcelImportResult result;
  final ImportPlan plan;

  /// The seven dates of the chosen week.
  final List<DateTime> weekDays;
  final VoidCallback onPrevWeek;
  final VoidCallback onNextWeek;
  final VoidCallback onThisWeek;
  final ValueChanged<ImportMode> onMode;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final bool busy;
  final bool saveFailed;

  @override
  Widget build(BuildContext context) {
    final ui = UiStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    final loc = Localizations.localeOf(context).toString();
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final muted = scheme.onSurface.withValues(alpha: 0.65);

    final weekLabel =
        '${localizeDigits(loc, DateFormat.MMMd(loc).format(weekDays.first))} \u2013 '
        '${localizeDigits(loc, DateFormat.MMMd(loc).format(weekDays.last))}';

    final issues = [
      ...result.issuesOf(ImportSeverity.error),
      ...result.issuesOf(ImportSeverity.warning),
      ...result.issuesOf(ImportSeverity.info),
    ];
    final hasProblems =
        result.issuesOf(ImportSeverity.error).isNotEmpty ||
        result.issuesOf(ImportSeverity.warning).isNotEmpty;

    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: Text(ui.t('xlPreviewTitle'))),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ---- summary
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ui.t('xlFile', {'name': fileName}),
                      style: TextStyle(color: muted),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      ui.t('xlSummary', {'n': '${plan.activities.length}'}),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (plan.activities.isEmpty) ...[
                      const SizedBox(height: 6),
                      Text(ui.t('xlNoActivities')),
                    ],
                  ],
                ),
              ),
            ),

            // ---- week and mode
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ui.t('xlWeekLabel'), style: TextStyle(color: muted)),
                    Row(
                      children: [
                        IconButton(
                          tooltip: ui.t('xlWeekPrev'),
                          icon: Icon(
                            rtl
                                ? Icons.chevron_right_rounded
                                : Icons.chevron_left_rounded,
                          ),
                          onPressed: busy ? null : onPrevWeek,
                        ),
                        Expanded(
                          child: Center(
                            child: Text(
                              weekLabel,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: ui.t('xlWeekNext'),
                          icon: Icon(
                            rtl
                                ? Icons.chevron_left_rounded
                                : Icons.chevron_right_rounded,
                          ),
                          onPressed: busy ? null : onNextWeek,
                        ),
                      ],
                    ),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: busy ? null : onThisWeek,
                        icon: const Icon(Icons.today_rounded, size: 18),
                        label: Text(ui.t('ttThisWeek')),
                      ),
                    ),
                    if (plan.existingCount > 0) ...[
                      const Divider(height: 24),
                      Text(
                        ui.t('xlExistingInWeek', {
                          'n': '${plan.existingCount}',
                        }),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ImportMode>(
                          segments: [
                            ButtonSegment(
                              value: ImportMode.add,
                              label: Text(ui.t('xlModeAdd')),
                            ),
                            ButtonSegment(
                              value: ImportMode.replace,
                              label: Text(ui.t('xlModeReplace')),
                            ),
                          ],
                          selected: {plan.mode},
                          onSelectionChanged: busy
                              ? null
                              : (s) => onMode(s.single),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        plan.mode == ImportMode.add
                            ? ui.t('xlModeAddHint')
                            : ui.t('xlModeReplaceHint'),
                        style: TextStyle(color: muted),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // ---- conflicts with what is already there
            if (plan.mode == ImportMode.add && plan.conflicts.identical > 0)
              _Note(
                icon: Icons.content_copy_rounded,
                color: scheme.tertiary,
                text: ui.t('xlConflictIdentical', {
                  'n': '${plan.conflicts.identical}',
                }),
              ),
            if (plan.mode == ImportMode.add && plan.conflicts.overlapping > 0)
              _Note(
                icon: Icons.layers_rounded,
                color: scheme.tertiary,
                text: ui.t('xlConflictExisting', {
                  'n': '${plan.conflicts.overlapping}',
                }),
              ),

            // ---- overlaps among the imported activities
            if (plan.overlaps.total > 0)
              Card(
                child: ExpansionTile(
                  leading: Icon(Icons.layers_rounded, color: scheme.tertiary),
                  title: Text(
                    '${ui.t('xlOverlapsTitle')} (${plan.overlaps.total})',
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ui.t('xlOverlapsSummary', {
                        'n': '${plan.overlaps.total}',
                      }),
                    ),
                    const SizedBox(height: 8),
                    for (final o in plan.overlaps.shown)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          ui.t('xlOverlapItem', {
                            'day': DateFormat.E(loc).format(o.second.start),
                            'a': o.first.title,
                            'ta': _timeSpan(o.first),
                            'b': o.second.title,
                            'tb': _timeSpan(o.second),
                          }),
                        ),
                      ),
                    if (plan.overlaps.total > plan.overlaps.shown.length)
                      Text(
                        ui.t('xlOverlapsMore', {
                          'n':
                              '${plan.overlaps.total - plan.overlaps.shown.length}',
                        }),
                      ),
                  ],
                ),
              ),

            // ---- problems found while reading the file
            if (issues.isNotEmpty)
              Card(
                child: ExpansionTile(
                  initiallyExpanded: hasProblems,
                  leading: Icon(
                    hasProblems
                        ? Icons.warning_amber_rounded
                        : Icons.info_outline_rounded,
                    color: hasProblems ? scheme.error : muted,
                  ),
                  title: Text(ui.t('xlIssuesTitle', {'n': '${issues.length}'})),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final i in issues.take(100))
                      _IssueRow(
                        issue: i,
                        message: issueMessage(ui, i, rtl: rtl),
                        severityLabel: ui.t(switch (i.severity) {
                          ImportSeverity.error => 'xlSevError',
                          ImportSeverity.warning => 'xlSevWarning',
                          ImportSeverity.info => 'xlSevInfo',
                        }),
                      ),
                    if (issues.length > 100)
                      Text(
                        ui.t('xlOverlapsMore', {'n': '${issues.length - 100}'}),
                      ),
                  ],
                ),
              ),

            // ---- the activities, in their own colors
            if (plan.activities.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                ui.t('xlActivitiesTitle'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              ..._activityList(ui, loc, muted),
            ],
            const SizedBox(height: 8),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (saveFailed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      ui.t('xlImportFailed'),
                      style: TextStyle(color: scheme.error),
                    ),
                  ),
                Row(
                  children: [
                    TextButton(
                      onPressed: busy ? null : onCancel,
                      child: Text(ui.t('xlCancel')),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: (busy || !plan.canImport) ? null : onConfirm,
                        child: busy
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                ui.t('xlConfirm', {
                                  'n': '${plan.activities.length}',
                                }),
                              ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The activities grouped by date, each drawn in its own color with text
  /// that reads on it.
  List<Widget> _activityList(UiStrings ui, String loc, Color muted) {
    final out = <Widget>[];
    DateTime? currentDay;
    for (final a in plan.activities) {
      final day = DateTime(a.start.year, a.start.month, a.start.day);
      if (currentDay != day) {
        currentDay = day;
        out.add(
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 6),
            child: Text(
              '${DateFormat.EEEE(loc).format(day)} \u00B7 '
              '${localizeDigits(loc, DateFormat.MMMd(loc).format(day))}',
              style: TextStyle(color: muted, fontWeight: FontWeight.w600),
            ),
          ),
        );
      }
      final bg = importedSlotColor(a.colorArgb);
      final fg = onSlotColor(bg);
      final caption = [
        a.source.explicitTime ? ui.t('xlTimeWritten') : ui.t('xlTimeFromCell'),
        if (a.colorArgb == null) ui.t('xlColorAuto'),
      ].join(' \u00B7 ');
      out.add(
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  a.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _timeSpan(a),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    caption,
                    style: TextStyle(
                      color: fg.withValues(alpha: 0.8),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    return out;
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.color, required this.text});

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(child: Text(text)),
        ],
      ),
    ),
  );
}

class _IssueRow extends StatelessWidget {
  const _IssueRow({
    required this.issue,
    required this.message,
    required this.severityLabel,
  });

  final ImportIssue issue;
  final String message;
  final String severityLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (issue.severity) {
      ImportSeverity.error => (Icons.error_outline_rounded, scheme.error),
      ImportSeverity.warning => (
        Icons.warning_amber_rounded,
        AppColors.warning,
      ),
      ImportSeverity.info => (
        Icons.info_outline_rounded,
        scheme.onSurface.withValues(alpha: 0.6),
      ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Tooltip(
            message: severityLabel,
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
    );
  }
}

/// The preview with its state: the chosen week, Add or Replace, and the write.
///
/// Pops with an [ImportOutcome] when the activities were imported, or with
/// null when the user cancelled. Nothing is written before the explicit
/// confirmation, and replacing a week asks once more.
class ExcelImportPreviewScreen extends ConsumerStatefulWidget {
  const ExcelImportPreviewScreen({
    super.key,
    required this.fileName,
    required this.result,
    required this.initialWeek,
  });

  final String fileName;
  final ExcelImportResult result;

  /// The week on screen in the timetable (0 = this week): the default target.
  final int initialWeek;

  @override
  ConsumerState<ExcelImportPreviewScreen> createState() =>
      _ExcelImportPreviewScreenState();
}

class _ExcelImportPreviewScreenState
    extends ConsumerState<ExcelImportPreviewScreen> {
  late int _week = widget.initialWeek;
  ImportMode _mode = ImportMode.add;
  bool _busy = false;
  bool _failed = false;

  DateTime _weekStart(BuildContext context, int week) {
    final locale = Localizations.localeOf(context);
    final startWd = weekStartWeekdayFor(
      locale.languageCode,
      countryCode: locale.countryCode,
    );
    final base = weekStartOf(DateTime.now(), startWd);
    return DateTime(base.year, base.month, base.day + 7 * week);
  }

  ImportPlan _plan(BuildContext context) {
    final weekStart = _weekStart(context, _week);
    final tasks = ref.watch(tasksProvider).valueOrNull ?? const <TaskRow>[];
    final existing = existingSlotsInWeek(tasks, weekStart);
    return buildImportPlan(
      result: widget.result,
      weekStart: weekStart,
      existing: existing,
      // With nothing in the week there is no choice to make.
      mode: existing.isEmpty ? ImportMode.add : _mode,
    );
  }

  Future<void> _confirm(ImportPlan plan) async {
    final ui = UiStrings.of(context);
    if (plan.mode == ImportMode.replace && plan.replacedCount > 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(ui.t('xlReplaceConfirmTitle')),
          content: Text(
            ui.t('xlReplaceConfirmBody', {
              'removed': '${plan.replacedCount}',
              'added': '${plan.activities.length}',
            }),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(ui.t('xlCancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(ui.t('xlReplaceConfirmButton')),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      final count = await ref.read(taskRepositoryProvider).importScheduled(
        <ScheduledDraft>[
          for (final a in plan.activities)
            (title: a.title, start: a.start, end: a.end, color: a.colorArgb),
        ],
        replaceWeekStart: plan.mode == ImportMode.replace
            ? plan.weekStart
            : null,
      );
      if (!mounted) return;
      Navigator.of(context).pop(ImportOutcome(_week, count));
    } catch (e, st) {
      debugPrint('Excel import: $e\n$st');
      if (mounted) {
        setState(() {
          _busy = false;
          _failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = _plan(context);
    final weekStart = plan.weekStart;
    return ExcelImportPreviewView(
      fileName: widget.fileName,
      result: widget.result,
      plan: plan,
      weekDays: [
        for (var i = 0; i < 7; i++)
          DateTime(weekStart.year, weekStart.month, weekStart.day + i),
      ],
      busy: _busy,
      saveFailed: _failed,
      onPrevWeek: () => setState(() => _week--),
      onNextWeek: () => setState(() => _week++),
      onThisWeek: () => setState(() => _week = 0),
      onMode: (m) => setState(() => _mode = m),
      onConfirm: () => _confirm(plan),
      onCancel: () => Navigator.of(context).pop(),
    );
  }
}
