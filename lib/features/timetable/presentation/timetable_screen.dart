import 'dart:io' show File;
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/app_pickers.dart';
import '../../../core/database/app_database.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../core/localization/regional.dart';
import '../../../core/localization/ui_strings.dart';
import '../../../core/routing/shell_scope.dart';
import '../../../core/services/preferences_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/validation/required_text.dart';
import '../../../shared/widgets/color_choices.dart';
import '../../../shared/widgets/duration_field.dart';
import '../../../shared/widgets/subtle_choice_chip.dart';
import '../../tasks/data/task_providers.dart';
import '../../tasks/presentation/task_style.dart';
import '../data/excel_template_builder.dart';
import '../data/excel_timetable_files.dart';
import '../data/excel_timetable_parser.dart';
import '../data/slot_presets.dart';
import '../domain/excel_export_plan.dart';
import '../domain/timetable_density.dart';
import '../domain/timetable_models.dart';
import 'excel_import_preview_screen.dart';
import 'import_messages.dart';
import 'slot_style.dart';

const double _gutterW = 46;
const double _headerH = 52;

Color _slotColor(TaskRow t, Map<String, CategoryRow> cats) {
  if (t.slotColor != null) return Color(t.slotColor!);
  final c = cats[t.categoryId];
  if (c != null) return Color(c.colorValue);
  return priorityColor(t.priority);
}

class TimetableScreen extends ConsumerStatefulWidget {
  const TimetableScreen({super.key});

  @override
  ConsumerState<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends ConsumerState<TimetableScreen> {
  static const _hourHeightKey = 'timetable_hour_height';
  static const _fitDayKey = 'timetable_fit_day';

  int _week = 0;

  /// Saved row height and "fit the whole day" choice (the density control).
  double _hourHeight = kDefaultHourHeight;
  bool _fitDay = false;

  /// Row height the grid really uses with "fit the whole day" (it follows the
  /// window, so the density slider can show it).
  double _fittedHour = kDefaultHourHeight;
  late final ScrollController _vertical;
  final ScrollController _hBody = ScrollController();
  final ScrollController _hHead = ScrollController();

  @override
  void initState() {
    super.initState();
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      _hourHeight = clampHourHeight(
        prefs.getDouble(_hourHeightKey) ?? kDefaultHourHeight,
      );
      _fitDay = prefs.getBool(_fitDayKey) ?? false;
    } catch (_) {
      // No preferences available (e.g. a bare widget test): the defaults.
    }
    final h = math.min(17, math.max(0, DateTime.now().hour - 1));
    _vertical = ScrollController(
      initialScrollOffset: _fitDay ? 0 : h * _hourHeight,
    );
    _hBody.addListener(_syncHead);
  }

  /// Applies a new row height, keeping the hour at the top of the view in
  /// place, and saves the choice.
  void _setDensity({
    double? hourHeight,
    bool? fitDay,
    required double current,
  }) {
    final next = hourHeight == null ? _hourHeight : clampHourHeight(hourHeight);
    setState(() {
      _hourHeight = next;
      if (fitDay != null) _fitDay = fitDay;
    });
    if (_vertical.hasClients && current > 0) {
      final target = _vertical.offset * next / current;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_vertical.hasClients) return;
        final p = _vertical.position;
        _vertical.jumpTo(target.clamp(p.minScrollExtent, p.maxScrollExtent));
      });
    }
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      prefs.setDouble(_hourHeightKey, _hourHeight);
      prefs.setBool(_fitDayKey, _fitDay);
    } catch (_) {}
  }

  void _syncHead() {
    if (!_hHead.hasClients || !_hBody.hasClients) return;
    final p = _hHead.position;
    final o = _hBody.offset.clamp(p.minScrollExtent, p.maxScrollExtent);
    if ((p.pixels - o).abs() > 0.5) _hHead.jumpTo(o);
  }

  @override
  void dispose() {
    _hBody.removeListener(_syncHead);
    _vertical.dispose();
    _hBody.dispose();
    _hHead.dispose();
    super.dispose();
  }

  void _openEditor({
    TaskRow? task,
    DateTime? day,
    int? startMin,
    required List<DateTime> weekDays,
  }) {
    if (ShellScope.usesBottomNavOf(context)) {
      // Phones: a full page like Add Task / Add Event.
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _SlotEditor(
            asPage: true,
            task: task,
            weekDays: weekDays,
            initialDay: day,
            initialStartMin: startMin,
          ),
        ),
      );
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _SlotEditor(
        task: task,
        weekDays: weekDays,
        initialDay: day,
        initialStartMin: startMin,
      ),
    );
  }

  Future<void> _copyWeek(DateTime weekStart) async {
    final ui = UiStrings.of(context);
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(taskRepositoryProvider);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(ui.t('ttCopyConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.actionSave),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final n = await repo.copyWeekForward(weekStart);
    messenger.showSnackBar(
      SnackBar(content: Text(ui.t('ttCopied', {'n': '$n'}))),
    );
  }

  /// Generates the empty Excel timetable in the app language and lets the
  /// user save it. Nothing in the timetable data is read or changed.
  Future<void> _downloadTemplate() async {
    final ui = UiStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final country = Localizations.localeOf(context).countryCode;
    try {
      final bytes = buildTimetableTemplate(
        languageCode: language,
        countryCode: country,
        texts: ExcelTemplateTexts(
          sheetName: ui.t('xlSheet'),
          title: ui.t('xlTitle'),
          hint: ui.t('xlHint'),
          timeHeader: ui.t('xlTimeHeader'),
          notes: [for (var i = 1; i <= 5; i++) ui.t('xlNote$i')],
        ),
      );
      final path = await ExcelTimetableFiles.save(
        fileName: 'focus-timetable-template.xlsx',
        bytes: bytes,
      );
      if (path == null) return; // the user cancelled the save dialog
      messenger.showSnackBar(
        SnackBar(content: Text(ui.t('xlSaved', {'path': path}))),
      );
    } catch (e, st) {
      debugPrint('Excel template: $e\n$st');
      messenger.showSnackBar(SnackBar(content: Text(ui.t('xlSaveFailed'))));
    }
  }

  /// Exports the week on screen to an Excel file that the importer reads back.
  /// Only reads timetable data; nothing is changed.
  Future<void> _exportExcel() async {
    final ui = UiStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final country = Localizations.localeOf(context).countryCode;
    final locale = Localizations.localeOf(context).toString();
    try {
      final base = weekStartOf(
        DateTime.now(),
        weekStartWeekdayFor(language, countryCode: country),
      );
      final weekStart = DateTime(base.year, base.month, base.day + 7 * _week);
      final weekEnd = DateTime(
        weekStart.year,
        weekStart.month,
        weekStart.day + 7,
      );

      final tasks = ref.read(tasksProvider).valueOrNull ?? const <TaskRow>[];
      final cats =
          ref.read(categoriesProvider).valueOrNull ?? const <CategoryRow>[];
      final catById = {for (final c in cats) c.id: c};

      // The color written is the one the timetable shows for the activity.
      final activities = <ExportActivity>[];
      for (final t in tasks) {
        final s = t.startAt;
        final e = t.endAt;
        if (s == null || e == null) continue;
        if (s.isBefore(weekStart) || !s.isBefore(weekEnd)) continue;
        final m = slotMinutes(s, e);
        activities.add(
          ExportActivity(
            title: t.title,
            weekday: s.weekday,
            startMin: m.start,
            endMin: m.end,
            colorArgb: _slotColor(t, catById).toARGB32() | 0xFF000000,
          ),
        );
      }
      if (activities.isEmpty) {
        messenger.showSnackBar(SnackBar(content: Text(ui.t('xlExportEmpty'))));
        return;
      }

      final last = DateTime(weekStart.year, weekStart.month, weekStart.day + 6);
      final range =
          '${localizeDigits(locale, DateFormat.MMMd(locale).format(weekStart))} \u2013 '
          '${localizeDigits(locale, DateFormat.MMMd(locale).format(last))}';
      final result = buildTimetableExport(
        languageCode: language,
        countryCode: country,
        texts: ExcelTemplateTexts(
          sheetName: ui.t('xlSheet'),
          title: '${ui.t('xlTitle')} \u00B7 $range',
          hint: ui.t('xlHint'),
          timeHeader: ui.t('xlTimeHeader'),
          notes: [for (var i = 1; i <= 5; i++) ui.t('xlNote$i')],
        ),
        activities: activities,
      );
      if (result.exportedCount == 0) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              ui.t('xlExportSkipped', {'n': '${result.plan.skipped.length}'}),
            ),
          ),
        );
        return;
      }

      final stamp = DateFormat('yyyy-MM-dd').format(weekStart);
      final path = await ExcelTimetableFiles.save(
        fileName: 'focus-timetable-$stamp.xlsx',
        bytes: result.bytes,
      );
      if (path == null) return; // the user cancelled the save dialog

      final notes = <String>[
        ui.t('xlExported', {'n': '${result.exportedCount}', 'path': path}),
        if (result.plan.skipped.isNotEmpty)
          ui.t('xlExportSkipped', {'n': '${result.plan.skipped.length}'}),
        if (result.plan.moved > 0)
          ui.t('xlExportMoved', {'n': '${result.plan.moved}'}),
      ];
      messenger.showSnackBar(
        SnackBar(
          content: Text(notes.join('\n')),
          duration: Duration(seconds: notes.length > 1 ? 10 : 4),
        ),
      );
    } catch (e, st) {
      debugPrint('Excel export: $e\n$st');
      messenger.showSnackBar(SnackBar(content: Text(ui.t('xlExportFailed'))));
    }
  }

  /// Reads an Excel timetable and shows what it holds. Nothing is written
  /// until the user confirms in the preview.
  Future<void> _importExcel() async {
    final ui = UiStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final picked = await FilePicker.platform.pickFiles(
        dialogTitle: ui.t('xlMenuImport'),
        type: FileType.custom,
        allowedExtensions: const ['xlsx'],
      );
      final path = (picked == null || picked.files.isEmpty)
          ? null
          : picked.files.first.path;
      if (path == null) return; // the user cancelled the dialog

      final bytes = await File(path).readAsBytes();
      // Off the UI thread: a large file must not freeze the screen.
      final result = await compute(parseExcelTimetable, bytes);
      if (!mounted) return;

      final failure = result.failure;
      if (failure != null) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(ui.t('xlCantReadTitle')),
            content: Text(failureMessage(ui, failure)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(ui.t('xlOk')),
              ),
            ],
          ),
        );
        return;
      }

      final outcome = await navigator.push<ImportOutcome>(
        MaterialPageRoute<ImportOutcome>(
          builder: (_) => ExcelImportPreviewScreen(
            fileName: path.split(RegExp(r'[\\/]')).last,
            result: result,
            initialWeek: _week,
          ),
        ),
      );
      if (outcome == null || !mounted) return;
      setState(() => _week = outcome.week); // show what was just imported
      messenger.showSnackBar(
        SnackBar(content: Text(ui.t('xlImported', {'n': '${outcome.count}'}))),
      );
    } catch (e, st) {
      debugPrint('Excel import: $e\n$st');
      messenger.showSnackBar(SnackBar(content: Text(ui.t('xlImportFailed'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ui = UiStrings.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final line = theme.colorScheme.onSurface.withValues(alpha: 0.12);
    final locale = Localizations.localeOf(context);
    final loc = locale.toString();
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final screenSize = MediaQuery.sizeOf(context);
    // A phone turned sideways: a leaner header leaves the height to the grid.
    final compact = isCompactHeight(screenSize.height);

    final tasks = ref.watch(tasksProvider).valueOrNull ?? const <TaskRow>[];
    final cats =
        ref.watch(categoriesProvider).valueOrNull ?? const <CategoryRow>[];
    final catById = {for (final c in cats) c.id: c};

    final startWd = weekStartWeekdayFor(
      locale.languageCode,
      countryCode: locale.countryCode,
    );
    final now = DateTime.now();
    final base = weekStartOf(now, startWd);
    final weekStart = DateTime(base.year, base.month, base.day + 7 * _week);
    final days = [
      for (var i = 0; i < 7; i++)
        DateTime(weekStart.year, weekStart.month, weekStart.day + i),
    ];
    final weekEnd = DateTime(
      weekStart.year,
      weekStart.month,
      weekStart.day + 7,
    );

    final byDay = List.generate(7, (_) => <TaskRow>[]);
    final byId = <String, TaskRow>{};
    for (final t in tasks) {
      final s = t.startAt;
      final e = t.endAt;
      if (s == null || e == null) continue;
      if (s.isBefore(weekStart) || !s.isBefore(weekEnd)) continue;
      final idx =
          (DateTime(s.year, s.month, s.day).difference(weekStart).inHours / 24)
              .round()
              .clamp(0, 6);
      byDay[idx].add(t);
      byId[t.id] = t;
    }

    final label =
        '${localizeDigits(loc, DateFormat.MMMd(loc).format(days.first))} – ${localizeDigits(loc, DateFormat.MMMd(loc).format(days.last))}';

    final mobileLayout = ShellScope.usesBottomNavOf(context);
    final overflowMenu = PopupMenuButton<String>(
      onSelected: (v) {
        if (v == 'copy') _copyWeek(weekStart);
        if (v == 'xlTemplate') _downloadTemplate();
        if (v == 'xlImport') _importExcel();
        if (v == 'xlExport') _exportExcel();
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'copy', child: Text(ui.t('ttCopyWeek'))),
        PopupMenuItem(value: 'xlTemplate', child: Text(ui.t('xlMenuTemplate'))),
        PopupMenuItem(value: 'xlImport', child: Text(ui.t('xlMenuImport'))),
        PopupMenuItem(value: 'xlExport', child: Text(ui.t('xlMenuExport'))),
      ],
    );

    final weekNav = Padding(
      padding: EdgeInsets.fromLTRB(
        DesktopLayout.isWide(context) ? 4 : 8,
        compact ? 0 : 4,
        DesktopLayout.isWide(context) ? 4 : 8,
        0,
      ),
      child: Row(
        children: [
          IconButton(
            icon: Icon(
              rtl ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
            ),
            onPressed: () => setState(() => _week--),
          ),
          Expanded(
            child: Center(
              child: Text(
                label,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          if (_week != 0)
            TextButton(
              onPressed: () => setState(() => _week = 0),
              child: Text(ui.t('ttThisWeek')),
            ),
          IconButton(
            icon: Icon(
              rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
            ),
            onPressed: () => setState(() => _week++),
          ),
          if (!ShellScope.usesBottomNavOf(context)) overflowMenu,
        ],
      ),
    );

    final gridHourHeight = _fitDay ? _fittedHour : _hourHeight;
    final densityControls = _DensityControls(
      hourHeight: gridHourHeight,
      fitDay: _fitDay,
      title: ui.t('ttDensity'),
      fitLabel: ui.t('ttFitDay'),
      smallerLabel: ui.t('ttSmaller'),
      largerLabel: ui.t('ttLarger'),
      onHeight: (v) =>
          _setDensity(hourHeight: v, fitDay: false, current: gridHourHeight),
      onFit: (on) => _setDensity(
        hourHeight: on ? null : gridHourHeight,
        fitDay: on,
        current: gridHourHeight,
      ),
    );

    return Scaffold(
      // Desktop: no separate title row (the sidebar already names the page);
      // the overflow menu lives in the week toolbar below. Phones keep the
      // app bar unchanged.
      appBar: mobileLayout
          ? AppBar(
              toolbarHeight: compact ? 44 : null,
              title: Text(ui.t('ttTitle')),
              actions: [
                // On the mobile layout the shell has no app bar of its own
                // here, so Settings stays reachable from this one.
                IconButton(
                  tooltip: AppLocalizations.of(context).settings,
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => context.push('/settings'),
                ),
                overflowMenu,
              ],
            )
          : null,
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditor(
          day: _week == 0 ? DateTime(now.year, now.month, now.day) : days.first,
          startMin: 540,
          weekDays: days,
        ),
        child: const Icon(Icons.add_rounded),
      ),
      body: Column(
        children: [
          if (compact && screenSize.width >= 520)
            // Sideways phone: week navigation and density share one row.
            Row(
              children: [
                Expanded(flex: 3, child: weekNav),
                Expanded(flex: 2, child: densityControls),
              ],
            )
          else ...[
            weekNav,
            if (!compact)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  ui.t('ttHint'),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
            densityControls,
          ],
          if (!compact) const SizedBox(height: 4),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                final dayW = math.max(104.0, (c.maxWidth - _gutterW) / 7);
                final headerH = compact ? 44.0 : _headerH;
                // Recomputed on every resize / rotation of the window.
                final hourH = effectiveHourHeight(
                  stored: _hourHeight,
                  fitDay: _fitDay,
                  viewportHeight: c.maxHeight - headerH - 1,
                );
                if (_fitDay && (hourH - _fittedHour).abs() > 0.1) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) setState(() => _fittedHour = hourH);
                  });
                }
                return Column(
                  children: [
                    SizedBox(
                      height: headerH,
                      child: Row(
                        children: [
                          const SizedBox(width: _gutterW),
                          Expanded(
                            child: SingleChildScrollView(
                              controller: _hHead,
                              scrollDirection: Axis.horizontal,
                              physics: const NeverScrollableScrollPhysics(),
                              child: Row(
                                children: [
                                  for (final d in days)
                                    _HeaderCell(
                                      width: dayW,
                                      day: d,
                                      isToday:
                                          d.year == now.year &&
                                          d.month == now.month &&
                                          d.day == now.day,
                                      locale: loc,
                                      line: line,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: line),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: _vertical,
                        child: SizedBox(
                          height: hourH * 24,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: _gutterW,
                                child: Column(
                                  children: [
                                    for (var h = 0; h < 24; h++)
                                      SizedBox(
                                        height: hourH,
                                        child: Align(
                                          alignment: Alignment.topCenter,
                                          child: Padding(
                                            padding: const EdgeInsets.only(
                                              top: 2,
                                            ),
                                            child: Text(
                                              fmtMin(h * 60),
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: muted,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Expanded(
                                child: SingleChildScrollView(
                                  controller: _hBody,
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      for (var i = 0; i < 7; i++)
                                        _DayColumn(
                                          width: dayW,
                                          hourH: hourH,
                                          isToday:
                                              days[i].year == now.year &&
                                              days[i].month == now.month &&
                                              days[i].day == now.day,
                                          nowMin:
                                              (days[i].year == now.year &&
                                                  days[i].month == now.month &&
                                                  days[i].day == now.day)
                                              ? now.hour * 60 + now.minute
                                              : null,
                                          placed: layoutDay([
                                            for (final t in byDay[i])
                                              () {
                                                final m = slotMinutes(
                                                  t.startAt!,
                                                  t.endAt!,
                                                );
                                                return SlotBox(
                                                  t.id,
                                                  m.start,
                                                  m.end,
                                                );
                                              }(),
                                          ]),
                                          tasks: byId,
                                          colorOf: (t) =>
                                              _slotColor(t, catById),
                                          durationText: (m) =>
                                              formatDuration(l10n, m),
                                          line: line,
                                          // A tap opens a full-hour slot.
                                          onTapHour: (h) => _openEditor(
                                            day: days[i],
                                            startMin: h * 60,
                                            weekDays: days,
                                          ),
                                          onTapTask: (t) => _openEditor(
                                            task: t,
                                            weekDays: days,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell({
    required this.width,
    required this.day,
    required this.isToday,
    required this.locale,
    required this.line,
  });

  final double width;
  final DateTime day;
  final bool isToday;
  final String locale;
  final Color line;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        border: BorderDirectional(start: BorderSide(color: line)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            DateFormat.E(locale).format(day),
            style: TextStyle(
              fontSize: 12,
              color: scheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
          const SizedBox(height: 2),
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isToday ? scheme.primary : null,
            ),
            child: Text(
              '${day.day}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: isToday ? scheme.onPrimary : scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.line, this.hourH);

  final Color line;
  final double hourH;

  @override
  void paint(Canvas canvas, Size size) {
    final strong = Paint()
      ..color = line
      ..strokeWidth = 1;
    final faint = Paint()
      ..color = line.withValues(alpha: line.a * 0.45)
      ..strokeWidth = 1;
    for (var h = 0; h <= 24; h++) {
      final y = h * hourH;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), strong);
      if (h < 24) {
        canvas.drawLine(
          Offset(0, y + hourH / 2),
          Offset(size.width, y + hourH / 2),
          faint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GridPainter old) =>
      old.line != line || old.hourH != hourH;
}

class _DayColumn extends StatelessWidget {
  const _DayColumn({
    required this.width,
    required this.hourH,
    required this.isToday,
    required this.nowMin,
    required this.placed,
    required this.tasks,
    required this.colorOf,
    required this.durationText,
    required this.line,
    required this.onTapHour,
    required this.onTapTask,
  });

  final double width;
  final double hourH;
  final bool isToday;
  final int? nowMin;
  final List<Placed> placed;
  final Map<String, TaskRow> tasks;
  final Color Function(TaskRow) colorOf;
  final String Function(int minutes) durationText;
  final Color line;
  final void Function(int hour) onTapHour;
  final void Function(TaskRow task) onTapTask;

  Widget _block(Placed p, Color surface) {
    final t = tasks[p.box.id]!;
    final done = t.isCompleted;
    final h = math.max(18.0, (p.box.endMin - p.box.startMin) * hourH / 60 - 2);
    final laneW = (width - 2) / p.lanes;
    final c = colorOf(t);
    // The text color follows what is actually seen: the slot color as drawn
    // (translucent) over the screen background. Light colors, such as the
    // pastels picked in Excel, get dark text; dark ones keep white.
    final fg = onSlotColor(
      Color.alphaBlend(c.withValues(alpha: done ? 0.45 : 0.92), surface),
    );
    return Positioned(
      left: 1 + p.lane * laneW,
      top: p.box.startMin * hourH / 60 + 1,
      width: laneW - 1.5,
      height: h,
      child: GestureDetector(
        onTap: () => onTapTask(t),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          decoration: BoxDecoration(
            color: c.withValues(alpha: done ? 0.45 : 0.92),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.black.withValues(alpha: 0.12)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t.title,
                maxLines: h >= 40 ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  decoration: done ? TextDecoration.lineThrough : null,
                ),
              ),
              if (h >= 36)
                Text(
                  '${fmtMin(p.box.startMin)}–${fmtEnd(p.box.endMin)} · '
                  '${durationText(p.box.endMin - p.box.startMin)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg.withValues(alpha: 0.92),
                    fontSize: 10.5,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) {
        final hour = (d.localPosition.dy / hourH).floor().clamp(0, 23);
        onTapHour(hour);
      },
      child: Container(
        width: width,
        height: hourH * 24,
        decoration: BoxDecoration(
          color: isToday ? scheme.primary.withValues(alpha: 0.05) : null,
          border: BorderDirectional(start: BorderSide(color: line)),
        ),
        child: CustomPaint(
          painter: _GridPainter(line, hourH),
          child: Stack(
            fit: StackFit.expand,
            children: [
              for (final p in placed) _block(p, scheme.surface),
              if (nowMin != null)
                Positioned(
                  top: nowMin! * hourH / 60 - 1,
                  left: 0,
                  right: 0,
                  height: 2,
                  child: const IgnorePointer(
                    child: ColoredBox(color: Colors.redAccent),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Creates or edits an activity: a bottom sheet on desktop, a full page
/// ([asPage], with back arrow, title and a save check mark) on phones.
class _SlotEditor extends ConsumerStatefulWidget {
  const _SlotEditor({
    this.asPage = false,
    required this.weekDays,
    this.task,
    this.initialDay,
    this.initialStartMin,
  });

  final bool asPage;
  final TaskRow? task;
  final List<DateTime> weekDays;
  final DateTime? initialDay;
  final int? initialStartMin;

  @override
  ConsumerState<_SlotEditor> createState() => _SlotEditorState();
}

class _SlotEditorState extends ConsumerState<_SlotEditor> {
  final _title = TextEditingController();
  final _titleFocus = FocusNode();
  final _scroll = ScrollController();
  bool _existing = false;
  String? _taskId;
  Set<int> _dayIdx = {0};
  late DateTime _day;
  int _start = 540;
  int _end = 600;
  int? _color;
  bool _done = false;

  /// Message for the time / day / task / storage problems shown above the
  /// Save button. Cleared by every edit and at the start of every save.
  String? _error;

  /// Guards against double taps creating the same activity twice.
  bool _saving = false;

  /// True once Save was pressed with a blank name. The error text is always
  /// derived from the *current* name, so it can never be stale.
  bool _showNameError = false;

  bool get _editing => widget.task != null;

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    if (t != null) {
      final m = slotMinutes(t.startAt!, t.endAt!);
      _title.text = t.title;
      _day = DateTime(t.startAt!.year, t.startAt!.month, t.startAt!.day);
      _start = m.start;
      _end = m.end;
      _color = t.slotColor;
      _done = t.isCompleted;
    } else {
      final d = widget.initialDay ?? widget.weekDays.first;
      _day = DateTime(d.year, d.month, d.day);
      final i = widget.weekDays.indexWhere(
        (x) => x.year == d.year && x.month == d.month && x.day == d.day,
      );
      _dayIdx = {i >= 0 ? i : 0};
      // Full hour: from the top of the hour to the top of the next one.
      _start = ((widget.initialStartMin ?? 540) ~/ 60 * 60).clamp(0, 1380);
      _end = math.min(1440, _start + 60);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _titleFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  DateTime _at(DateTime d, int minutes) =>
      DateTime(d.year, d.month, d.day, 0, minutes);

  void _onNameChanged(String v) {
    final p = ref.read(slotPresetsProvider.notifier).find(v);
    setState(() {
      // Typing is a fresh start: no earlier error may stay on screen.
      _error = null;
      if (p != null && p.value != _color) _color = p.value;
    });
  }

  /// Picking a color that belongs to exactly one saved name fills the name.
  void _setColor(int? c) {
    setState(() {
      _color = c;
      if (c != null && !_existing && _title.text.trim().isEmpty) {
        final m = ref
            .read(slotPresetsProvider)
            .where((p) => p.value == c)
            .toList();
        if (m.length == 1) _title.text = m.first.name;
      }
    });
  }

  void _usePreset(ColorPreset p) {
    setState(() {
      _color = p.value;
      if (!_existing) _title.text = p.name;
      _error = null;
    });
  }

  Future<void> _pickStart() async {
    final r = await showAppTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: (_start ~/ 60) % 24, minute: _start % 60),
    );
    if (r == null) return;
    setState(() {
      _start = r.hour * 60 + r.minute;
      if (_end <= _start) _end = math.min(1440, _start + 60);
      _error = null;
    });
  }

  Future<void> _pickEnd() async {
    final ui = UiStrings.of(context);
    final r = await showAppTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: (_end ~/ 60) % 24, minute: _end % 60),
    );
    if (r == null) return;
    var v = r.hour * 60 + r.minute;
    if (v == 0) v = 1440; // 00:00 means midnight at the end of the day
    setState(() {
      if (v <= _start) {
        _error = ui.t('ttErrTime');
      } else {
        _end = v;
        _error = null;
      }
    });
  }

  Future<void> _pickDate() async {
    final r = await showAppDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(_day.year - 2),
      lastDate: DateTime(_day.year + 5),
    );
    if (r != null) {
      setState(() {
        _day = DateTime(r.year, r.month, r.day);
        _error = null;
      });
    }
  }

  void _toggleDay(int i, bool on) {
    setState(() {
      _error = null;
      if (_existing) {
        _dayIdx = {i};
      } else if (on) {
        _dayIdx = {..._dayIdx, i};
      } else {
        _dayIdx = {..._dayIdx}..remove(i);
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final ui = UiStrings.of(context);
    final l10n = AppLocalizations.of(context);

    // ---- validation: every problem gets its own message, checked top-down.
    // The name field exists whenever the user is not picking an existing task.
    if (!_existing && !hasText(_title.text)) {
      setState(() {
        _showNameError = true;
        _error = null;
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _titleFocus.requestFocus();
      });
      return;
    }
    if (_existing && _taskId == null) {
      setState(() => _error = ui.t('ttErrTask'));
      return;
    }
    if (_end <= _start || _end > 1440) {
      setState(() => _error = ui.t('ttErrTime'));
      return;
    }
    if (!_editing && _dayIdx.isEmpty) {
      setState(() => _error = ui.t('ttErrDay'));
      return;
    }

    // ---- persistence
    final repo = ref.read(taskRepositoryProvider);
    final presets = ref.read(slotPresetsProvider.notifier);
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      String? rememberName;
      if (_editing) {
        final t = widget.task!;
        final title = _title.text.trim();
        await repo.setSchedule(
          t.id,
          _at(_day, _start),
          _at(_day, _end),
          color: _color,
          title: title,
        );
        if (_done != t.isCompleted) await repo.toggleComplete(t.id, _done);
        rememberName = title;
      } else if (_existing) {
        final d = widget.weekDays[_dayIdx.first];
        await repo.setSchedule(
          _taskId!,
          _at(d, _start),
          _at(d, _end),
          color: _color,
        );
        final all = ref.read(tasksProvider).valueOrNull ?? const <TaskRow>[];
        for (final t in all) {
          if (t.id == _taskId) rememberName = t.title;
        }
      } else {
        final title = _title.text.trim();
        final idx = _dayIdx.toList()..sort();
        for (final i in idx) {
          final d = widget.weekDays[i];
          await repo.createScheduled(
            title: title,
            start: _at(d, _start),
            end: _at(d, _end),
            color: _color,
          );
        }
        rememberName = title;
      }
      final c = _color;
      if (rememberName != null && c != null) {
        await presets.remember(rememberName, c);
      }
    } catch (error, stack) {
      // A storage failure is reported as such, never as a missing name.
      debugPrint('FOCUS_SLOT_SAVE_ERROR: $error');
      debugPrintStack(stackTrace: stack);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = l10n.saveFailed;
      });
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final repo = ref.read(taskRepositoryProvider);
    final id = widget.task!.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l10n.deleteTaskQ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.actionDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await repo.deleteTask(id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ui = UiStrings.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final loc = Localizations.localeOf(context).toString();
    final tasks = ref.watch(tasksProvider).valueOrNull ?? const <TaskRow>[];
    final presets = ref.watch(slotPresetsProvider);
    final free =
        tasks.where((t) => !t.isCompleted && t.startAt == null).toList()..sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.asPage) ...[
          Text(
            _editing ? ui.t('ttEditSlot') : ui.t('ttNewSlot'),
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (!_editing)
          // Same compact chips as the Pending / Completed task filters.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final existing in const [false, true])
                SubtleChoiceChip(
                  label: existing ? ui.t('ttExisting') : ui.t('ttNewTask'),
                  selected: _existing == existing,
                  onSelected: () => setState(() {
                    _existing = existing;
                    if (_existing && _dayIdx.length > 1) {
                      _dayIdx = {_dayIdx.first};
                    }
                    _error = null;
                  }),
                ),
            ],
          ),
        const SizedBox(height: 12),
        if (_existing) ...[
          if (free.isEmpty)
            Text(
              ui.t('ttNoFree'),
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            )
          else
            DropdownButton<String>(
              isExpanded: true,
              hint: Text(ui.t('ttPickTask')),
              value: free.any((t) => t.id == _taskId) ? _taskId : null,
              items: [
                for (final t in free)
                  DropdownMenuItem(
                    value: t.id,
                    child: Text(t.title, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() {
                _error = null;
                _taskId = v;
                final t = free.firstWhere((x) => x.id == v);
                final est = t.estimatedMinutes;
                if (est != null && est > 0) {
                  _end = math.min(1440, _start + est);
                }
                final p = ref.read(slotPresetsProvider.notifier).find(t.title);
                if (p != null) _color = p.value;
              }),
            ),
        ] else
          TextField(
            controller: _title,
            focusNode: _titleFocus,
            onChanged: _onNameChanged,
            decoration: InputDecoration(
              labelText: ui.t('ttName'),
              errorText: _showNameError && !hasText(_title.text)
                  ? ui.t('ttErrName')
                  : null,
            ),
          ),
        if (presets.isNotEmpty) ...[
          heading(ui.t('ttSaved')),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final p in presets)
                InputChip(
                  avatar: CircleAvatar(backgroundColor: p.color),
                  label: Text(p.name),
                  onPressed: () => _usePreset(p),
                  onDeleted: () =>
                      ref.read(slotPresetsProvider.notifier).remove(p.name),
                ),
            ],
          ),
          Text(
            ui.t('ttSavedHint'),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ],
        if (_editing) ...[
          heading(ui.t('ttDay')),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              localizeDigits(loc, DateFormat.yMMMEd(loc).format(_day)),
            ),
            trailing: const Icon(Icons.edit_calendar_rounded),
            onTap: _pickDate,
          ),
        ] else ...[
          heading(ui.t('ttDays')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < widget.weekDays.length; i++)
                FilterChip(
                  label: Text(
                    '${DateFormat.E(loc).format(widget.weekDays[i])} ${widget.weekDays[i].day}',
                  ),
                  selected: _dayIdx.contains(i),
                  onSelected: (v) => _toggleDay(i, v),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(ui.t('ttStart')),
          trailing: Text(fmtMin(_start), style: theme.textTheme.titleMedium),
          onTap: _pickStart,
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(ui.t('ttEnd')),
          trailing: Text(fmtEnd(_end), style: theme.textTheme.titleMedium),
          onTap: _pickEnd,
        ),
        DurationField(
          label: ui.t('ttDuration'),
          minutes: math.max(1, _end - _start),
          minMinutes: 1,
          maxMinutes: math.max(1, 1440 - _start),
          step: 15,
          onChanged: (v) => setState(() {
            _end = _start + v;
            _error = null;
          }),
        ),
        heading(ui.t('ttColor')),
        ColorChoices(
          palette: categoryColors,
          value: _color,
          onChanged: _setColor,
          leading: [
            ChoiceChip(
              label: Text(l10n.accentAuto),
              selected: _color == null,
              onSelected: (_) => _setColor(null),
            ),
          ],
        ),
        if (_editing)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(ui.t('ttDone')),
            value: _done,
            onChanged: (v) => setState(() => _done = v ?? false),
          ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ],
        const SizedBox(height: 12),
        Text(
          ui.t('ttNote'),
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            if (!widget.asPage) ...[
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: const Icon(Icons.check_rounded),
                label: Text(l10n.actionSave),
              ),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  MaterialLocalizations.of(context).cancelButtonLabel,
                ),
              ),
            ],
            if (_editing) ...[
              TextButton(
                onPressed: () async {
                  await ref
                      .read(taskRepositoryProvider)
                      .clearSchedule(widget.task!.id);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(ui.t('ttUnschedule')),
              ),
              TextButton(
                onPressed: _delete,
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                child: Text(ui.t('ttDeleteTask')),
              ),
            ],
          ],
        ),
      ],
    );

    if (widget.asPage) {
      return Scaffold(
        appBar: AppBar(
          title: Text(_editing ? ui.t('ttEditSlot') : ui.t('ttNewSlot')),
          actions: [
            IconButton(
              tooltip: l10n.actionSave,
              icon: const Icon(Icons.check_rounded),
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                controller: _scroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: form,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: form,
      ),
    );
  }
}

/// Compact row-height control: a slider between "smaller" and "larger" rows
/// and a toggle that fits the whole day into the available height.
class _DensityControls extends StatelessWidget {
  const _DensityControls({
    required this.hourHeight,
    required this.fitDay,
    required this.title,
    required this.fitLabel,
    required this.smallerLabel,
    required this.largerLabel,
    required this.onHeight,
    required this.onFit,
  });

  final double hourHeight;
  final bool fitDay;
  final String title;
  final String fitLabel;
  final String smallerLabel;
  final String largerLabel;
  final ValueChanged<double> onHeight;
  final ValueChanged<bool> onFit;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          Icon(
            Icons.density_small_rounded,
            size: 20,
            color: palette.textSecondary,
            semanticLabel: smallerLabel,
          ),
          Expanded(
            child: Slider(
              key: const ValueKey('timetable-density-slider'),
              min: kMinHourHeight,
              max: kMaxHourHeight,
              value: clampHourHeight(hourHeight),
              label: title,
              semanticFormatterCallback: (v) => '$title ${v.round()}',
              onChanged: onHeight,
            ),
          ),
          Icon(
            Icons.density_large_rounded,
            size: 20,
            color: palette.textSecondary,
            semanticLabel: largerLabel,
          ),
          IconButton(
            key: const ValueKey('timetable-fit-day'),
            tooltip: fitLabel,
            isSelected: fitDay,
            icon: const Icon(Icons.fit_screen_outlined),
            selectedIcon: Icon(
              Icons.fit_screen_rounded,
              color: palette.selected,
            ),
            onPressed: () => onFit(!fitDay),
          ),
        ],
      ),
    );
  }
}
