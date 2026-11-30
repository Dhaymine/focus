import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/generated/app_localizations.dart';
import '../../../core/localization/new_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/duration_field.dart';
import '../../../shared/widgets/number_stepper.dart';
import '../../../shared/widgets/page_body.dart';
import '../data/timer_config_controller.dart';
import '../domain/timer_config.dart';

/// Edits a draft; nothing is stored until the Save button is pressed.
class TimerSettingsScreen extends ConsumerStatefulWidget {
  const TimerSettingsScreen({super.key});

  @override
  ConsumerState<TimerSettingsScreen> createState() =>
      _TimerSettingsScreenState();
}

class _TimerSettingsScreenState extends ConsumerState<TimerSettingsScreen> {
  late TimerConfig _draft;
  late final TextEditingController _name;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _draft = ref.read(timerConfigProvider);
    _name = TextEditingController(text: _draft.sessionName);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _edit(TimerConfig c) => setState(() => _draft = c);

  void _closeSoon() {
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.pop();
    });
  }

  Future<void> _save() async {
    final ns = NewStrings.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(timerConfigProvider.notifier).update(_draft);
    if (!mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(ns.t('saved'))));
    _closeSoon();
  }

  Future<void> _askDiscard() async {
    final ns = NewStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ns.t('discardTitle')),
        content: Text(ns.t('discardBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ns.t('discard')),
          ),
        ],
      ),
    );
    if (ok == true && mounted) _closeSoon();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ns = NewStrings.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final saved = ref.watch(timerConfigProvider);
    final dirty = jsonEncode(_draft.toJson()) != jsonEncode(saved.toJson());
    final cfg = _draft;
    final total = cfg.totalStudyMinutes;

    return PopScope(
      canPop: !dirty || _leaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.timerSettings),
          actions: [
            IconButton(
              tooltip: ns.t('save'),
              icon: const Icon(Icons.check_rounded),
              onPressed: dirty ? _save : null,
            ),
          ],
        ),
        body: PageBody(
          children: [
            AppCard(
              child: TextField(
                controller: _name,
                maxLength: 40,
                decoration: InputDecoration(
                  labelText: ns.t('sessionName'),
                  hintText: ns.t('sessionNameHint'),
                ),
                onChanged: (v) => _edit(cfg.copyWith(sessionName: v)),
              ),
            ),
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                children: [
                  DurationField(
                    label: l10n.studyDuration,
                    minutes: cfg.studyMinutes,
                    minMinutes: 1,
                    maxMinutes: TimerConfig.maxStudy,
                    step: 5,
                    onChanged: (v) => _edit(cfg.copyWith(studyMinutes: v)),
                  ),
                  DurationField(
                    label: l10n.shortBreakDuration,
                    minutes: cfg.shortBreakMinutes,
                    minMinutes: 1,
                    maxMinutes: TimerConfig.maxShortBreak,
                    step: 1,
                    onChanged: (v) =>
                        _edit(cfg.copyWith(shortBreakMinutes: v)),
                  ),
                  DurationField(
                    label: l10n.longBreakDuration,
                    minutes: cfg.longBreakMinutes,
                    minMinutes: 1,
                    maxMinutes: TimerConfig.maxLongBreak,
                    step: 5,
                    onChanged: (v) => _edit(cfg.copyWith(longBreakMinutes: v)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  NumberStepper(
                    label: l10n.sessionsBeforeLongBreak,
                    value: cfg.sessionsBeforeLongBreak,
                    min: 1,
                    max: 12,
                    onChanged: (v) =>
                        _edit(cfg.copyWith(sessionsBeforeLongBreak: v)),
                  ),
                  NumberStepper(
                    label: l10n.cyclesCount,
                    value: cfg.cycles,
                    min: 1,
                    max: 20,
                    onChanged: (v) => _edit(cfg.copyWith(cycles: v)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.totalStudyLabel(
                        l10n.durationHm(total ~/ 60, total % 60)),
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(
                children: [
                  SwitchListTile(
                    title: Text(l10n.autoTransitions),
                    subtitle: Text(l10n.autoTransitionsDesc),
                    value: cfg.autoTransition,
                    onChanged: (v) => _edit(cfg.copyWith(autoTransition: v)),
                  ),
                  SwitchListTile(
                    title: Text(l10n.autoRepeat),
                    subtitle: Text(l10n.autoRepeatDesc),
                    value: cfg.autoRepeat,
                    onChanged: (v) => _edit(cfg.copyWith(autoRepeat: v)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppCard(
              child: DurationField(
                label: l10n.dailyGoalMinutes,
                minutes: cfg.dailyGoalMinutes,
                minMinutes: 10,
                maxMinutes: 1440,
                step: 15,
                onChanged: (v) => _edit(cfg.copyWith(dailyGoalMinutes: v)),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.appliesNextStart,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: dirty ? _save : null,
                  icon: const Icon(Icons.save_rounded),
                  label: Text(ns.t('save')),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    _name.clear();
                    _edit(const TimerConfig());
                  },
                  icon: const Icon(Icons.restore_rounded),
                  label: Text(l10n.resetDefaults),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
