import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/generated/app_localizations.dart';
import '../../../core/localization/new_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_body.dart';
import '../data/planner_controller.dart';
import '../domain/plan_models.dart';

String _dayName(BuildContext context, int weekday) =>
    DateFormat.E(Localizations.localeOf(context).toString())
        .format(DateTime(2024, 1, weekday)); // 2024-01-01 is a Monday

String _daysSummary(BuildContext context, NewStrings ns, List<int> days) {
  if (days.length == 7) return ns.t('everyDay');
  final order = weekdayOrder(Localizations.localeOf(context).languageCode);
  return [
    for (final d in order)
      if (days.contains(d)) _dayName(context, d),
  ].join(' · ');
}

String _time(BuildContext context, int minutes) =>
    TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);

class PlannerScreen extends ConsumerWidget {
  const PlannerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ns = NewStrings.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final locale = Localizations.localeOf(context).toString();
    final items = ref.watch(plannerProvider);
    final ctl = ref.read(plannerProvider.notifier);

    final occ = occurrencesFrom(items, DateTime.now(), days: 7);
    final byDay = <String, List<PlanOccurrence>>{};
    for (final o in occ) {
      byDay.putIfAbsent(o.key, () => []).add(o);
    }
    final todayKey = dateKey(DateTime.now());

    void open([PlanItem? item]) {
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => PlanEditorScreen(item: item),
      ));
    }

    return Scaffold(
      appBar: AppBar(title: Text(ns.t('planTitle'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: open,
        icon: const Icon(Icons.add_rounded),
        label: Text(ns.t('planAdd')),
      ),
      body: PageBody(
        children: [
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Column(
                children: [
                  Icon(Icons.calendar_month_rounded, size: 48, color: muted),
                  const SizedBox(height: 12),
                  Text(
                    ns.t('planEmpty'),
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    ns.t('planEmptyHint'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ],
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                ns.t('planNext7'),
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            for (final entry in byDay.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat.MMMEd(locale)
                                .format(entry.value.first.date) +
                            (entry.key == todayKey
                                ? ' · ${l10n.viewToday}'
                                : ''),
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      for (final o in entry.value)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(o.item.title),
                          subtitle: Text([
                            if (o.item.timeMin != null)
                              _time(context, o.item.timeMin!),
                            o.item.auto
                                ? ns.t('planAutoBadge')
                                : ns.t('planManualBadge'),
                          ].join(' · ')),
                          trailing: o.isDone
                              ? Chip(label: Text(ns.t('planAdded')))
                              : FilledButton.tonal(
                                  onPressed: () async {
                                    final messenger =
                                        ScaffoldMessenger.of(context);
                                    final ok = await ctl.transfer(o);
                                    if (ok) {
                                      messenger.showSnackBar(SnackBar(
                                          content: Text(ns.t('planMoved'))));
                                    }
                                  },
                                  child: Text(ns.t('planTransfer')),
                                ),
                        ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                ns.t('planRecurring'),
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            for (final it in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AppCard(
                  onTap: () => open(it),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              it.title,
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(_daysSummary(context, ns, it.days)),
                            Text(
                              [
                                it.timeMin == null
                                    ? ns.t('planNoTime')
                                    : _time(context, it.timeMin!),
                                it.auto
                                    ? ns.t('planAutoBadge')
                                    : ns.t('planManualBadge'),
                              ].join(' · '),
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(color: muted),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: it.enabled,
                        onChanged: (v) => ctl.setEnabled(it.id, v),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () async {
                          final ok = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              content: Text(ns.t('planDeleteQ')),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(ctx, false),
                                  child: Text(MaterialLocalizations.of(ctx)
                                      .cancelButtonLabel),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: Text(l10n.actionDelete),
                                ),
                              ],
                            ),
                          );
                          if (ok == true) await ctl.delete(it.id);
                        },
                      ),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 8),
          Text(
            ns.t('planNote'),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

class PlanEditorScreen extends ConsumerStatefulWidget {
  const PlanEditorScreen({super.key, this.item});

  /// null = new item.
  final PlanItem? item;

  @override
  ConsumerState<PlanEditorScreen> createState() => _PlanEditorScreenState();
}

class _PlanEditorScreenState extends ConsumerState<PlanEditorScreen> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final Set<int> _days = {1, 2, 3, 4, 5};
  int? _time;
  int _priority = 1;
  bool _auto = false;
  bool _enabled = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    if (it != null) {
      _title.text = it.title;
      _desc.text = it.description;
      _days
        ..clear()
        ..addAll(it.days);
      _time = it.timeMin;
      _priority = it.priority;
      _auto = it.auto;
      _enabled = it.enabled;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final cur = _time ?? 540;
    final r = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60),
    );
    if (r != null) setState(() => _time = r.hour * 60 + r.minute);
  }

  Future<void> _save() async {
    final ns = NewStrings.of(context);
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = ns.t('errTitle'));
      return;
    }
    if (_days.isEmpty) {
      setState(() => _error = ns.t('errDays'));
      return;
    }
    final ctl = ref.read(plannerProvider.notifier);
    final days = _days.toList()..sort();
    final old = widget.item;
    final item = old == null
        ? ctl.create(
            title: title,
            description: _desc.text.trim(),
            days: days,
            timeMin: _time,
            priority: _priority,
            auto: _auto,
            enabled: _enabled,
          )
        : old.copyWith(
            title: title,
            description: _desc.text.trim(),
            days: days,
            timeMin: _time,
            clearTime: _time == null,
            priority: _priority,
            auto: _auto,
            enabled: _enabled,
          );
    await ctl.upsert(item);
    // An automatic item for today is moved right away.
    unawaited(ctl.runAuto());
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ns = NewStrings.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final order = weekdayOrder(Localizations.localeOf(context).languageCode);

    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            text,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.item == null ? ns.t('planNew') : ns.t('planEdit')),
        actions: [
          IconButton(
            tooltip: ns.t('save'),
            icon: const Icon(Icons.check_rounded),
            onPressed: _save,
          ),
        ],
      ),
      body: PageBody(
        children: [
          AppCard(
            child: Column(
              children: [
                TextField(
                  controller: _title,
                  decoration: InputDecoration(labelText: ns.t('planItemTitle')),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _desc,
                  minLines: 2,
                  maxLines: 4,
                  decoration:
                      InputDecoration(labelText: l10n.taskDescriptionLabel),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(ns.t('planDays')),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final d in order)
                      FilterChip(
                        label: Text(_dayName(context, d)),
                        selected: _days.contains(d),
                        onSelected: (v) => setState(() {
                          if (v) {
                            _days.add(d);
                          } else {
                            _days.remove(d);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(ns.t('planTime')),
                  subtitle: Text(
                      _time == null ? ns.t('planNoTime') : _time(context)),
                  onTap: _pickTime,
                  trailing: _time == null
                      ? const Icon(Icons.schedule_rounded)
                      : IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(() => _time = null),
                        ),
                ),
                const SizedBox(height: 8),
                heading(l10n.priorityLabel),
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment(value: 0, label: Text(l10n.priorityLow)),
                    ButtonSegment(value: 1, label: Text(l10n.priorityMedium)),
                    ButtonSegment(value: 2, label: Text(l10n.priorityHigh)),
                  ],
                  selected: {_priority},
                  onSelectionChanged: (s) =>
                      setState(() => _priority = s.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(ns.t('planAuto')),
                  subtitle: Text(
                      _auto ? ns.t('planAutoDesc') : ns.t('planManualDesc')),
                  value: _auto,
                  onChanged: (v) => setState(() => _auto = v),
                ),
                SwitchListTile(
                  title: Text(ns.t('planEnabled')),
                  value: _enabled,
                  onChanged: (v) => setState(() => _enabled = v),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 8),
          Text(
            ns.t('planNote'),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  String _time(BuildContext context) =>
      TimeOfDay(hour: _timeValue ~/ 60, minute: _timeValue % 60).format(context);

  int get _timeValue => _time ?? 0;
}
