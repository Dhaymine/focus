import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/responsive.dart';
import '../../../shared/widgets/flat_progress_bar.dart';
import '../../../core/database/app_database.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../core/localization/new_strings.dart';
import '../../../core/localization/ui_strings.dart';
import '../../../core/services/mini_window_controller.dart';
import '../../../core/utils/platform_info.dart';
import '../../../shared/widgets/app_card.dart';
import '../../pomodoro/data/active_task_controller.dart';
import '../../pomodoro/data/session_name_controller.dart';
import '../../pomodoro/data/timer_controller.dart';
import '../../pomodoro/domain/timer_snapshot.dart';
import '../../pomodoro/presentation/segment_labels.dart';
import '../../pomodoro/presentation/timer_view.dart';
import '../../sounds/data/audio_service.dart';
import '../../tasks/data/task_providers.dart';
import '../data/focus_blocker.dart';
import '../data/focus_settings_controller.dart';
import '../data/strict.dart';
import 'strict_mode_screen.dart';

/// Content width from which the timer and the session panel sit side by side.
const double kFocusWideBreakpoint = 860;

/// Height given to the timer on the normal Focus screen.
///
/// [contentWidth] is the width of the page content (inside its padding) and
/// [availableHeight] the height of the area the screen lives in. Side by side,
/// the timer follows the height of the area so it lines up with the session
/// panel; stacked, it gets a share of the height so the session information
/// and controls below stay reachable without scrolling.
double focusTimerHeight({
  required double contentWidth,
  required double availableHeight,
}) {
  if (contentWidth >= kFocusWideBreakpoint) {
    return (availableHeight - 170).clamp(320.0, 440.0).toDouble();
  }
  final byHeight = (availableHeight * 0.46).clamp(240.0, 380.0).toDouble();
  return math.min(byHeight, math.max(240.0, contentWidth * 0.95));
}

class FocusScreen extends ConsumerWidget {
  const FocusScreen({super.key});

  /// One button that opens every settings page, including Block apps & sites.
  void _openHub(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ns = NewStrings.of(context);
    final ui = UiStrings.of(context);
    final strictOn = ref.read(focusSettingsProvider).strictMode;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      // Above the bottom navigation, tall enough for every entry, and
      // scrollable when the screen is too short (small iPhones, landscape).
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.tune_rounded),
              title: Text(l10n.timerSettings),
              onTap: () {
                Navigator.pop(ctx);
                context.push('/timer-settings');
              },
            ),
            ListTile(
              leading: const Icon(Icons.palette_outlined),
              title: Text(l10n.appearanceSettings),
              onTap: () {
                Navigator.pop(ctx);
                context.push('/appearance');
              },
            ),
            ListTile(
              leading: const Icon(Icons.music_note_rounded),
              title: Text(l10n.soundSettings),
              onTap: () {
                Navigator.pop(ctx);
                context.push('/sound-settings');
              },
            ),
            ListTile(
              leading: Icon(strictOn
                  ? Icons.lock_rounded
                  : Icons.lock_open_rounded),
              title: Text(ns.t('strictTitle')),
              trailing: Text(strictOn ? ui.t('on') : ui.t('off')),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const StrictModeScreen(),
                ));
              },
            ),
            ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: Text(ns.t('blockBtn')),
              onTap: () {
                Navigator.pop(ctx);
                context.push('/focus-mode');
              },
            ),
          ],
        ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ns = NewStrings.of(context);
    final alarm = ref.watch(alarmActiveProvider);

    const side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _InfoCard(),
        SizedBox(height: 16),
        _Controls(),
      ],
    );

    return LayoutBuilder(builder: (context, outer) {
      // Height of the area this screen lives in (unbounded only in odd hosts).
      final availableHeight =
          outer.maxHeight.isFinite ? outer.maxHeight : 700.0;
      return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: DesktopLayout.maxContentWidth(context, 1100),
        ),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (alarm) ...[
              AppCard(
                child: Row(
                  children: [
                    const Icon(Icons.notifications_active_rounded),
                    const SizedBox(width: 12),
                    Expanded(child: Text(l10n.alarmRinging)),
                    FilledButton(
                      onPressed:
                          ref.read(timerControllerProvider.notifier).stopAlarm,
                      child: Text(l10n.stopAlarm),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            const _StrictBanner(),
            const _BlockBanner(),
            const _TaskBanner(),
            LayoutBuilder(
              builder: (context, c) {
                final timer = LiveTimerView(
                  height: focusTimerHeight(
                    contentWidth: c.maxWidth,
                    availableHeight: availableHeight,
                  ),
                );
                if (c.maxWidth >= kFocusWideBreakpoint) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: timer),
                      const SizedBox(width: 16),
                      const Expanded(flex: 2, child: side),
                    ],
                  );
                }
                return Column(
                  children: [timer, const SizedBox(height: 16), side],
                );
              },
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton.tonalIcon(
                  onPressed: () => _openHub(context, ref),
                  icon: const Icon(Icons.settings_rounded),
                  label: Text(ns.t('settingsBtn')),
                ),
                // Desktop only: the mini window relies on the window manager.
                if (PlatformInfo.isDesktop)
                  OutlinedButton.icon(
                    onPressed: () =>
                        ref.read(miniWindowProvider.notifier).setMini(true),
                    icon: const Icon(Icons.picture_in_picture_alt_rounded),
                    label: Text(l10n.miniWindow),
                  ),
                OutlinedButton.icon(
                  onPressed: () => context.push('/timer-fullscreen'),
                  icon: const Icon(Icons.fullscreen_rounded),
                  label: Text(l10n.fullScreen),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    });
  }
}

class _StrictBanner extends ConsumerWidget {
  const _StrictBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(strictLockedProvider)) return const SizedBox.shrink();
    final ns = NewStrings.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        child: Row(
          children: [
            const Icon(Icons.lock_rounded),
            const SizedBox(width: 12),
            Expanded(child: Text(ns.t('strictBanner'))),
          ],
        ),
      ),
    );
  }
}

/// Shown while apps are being blocked.
class _BlockBanner extends ConsumerWidget {
  const _BlockBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(focusBlockerProvider);
    if (!status.active) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        onTap: () => context.push('/focus-mode'),
        child: Row(
          children: [
            const Icon(Icons.shield_rounded),
            const SizedBox(width: 12),
            Expanded(child: Text(l10n.blockStatusActive)),
          ],
        ),
      ),
    );
  }
}

/// Shows the task the running timer is linked to.
class _TaskBanner extends ConsumerWidget {
  const _TaskBanner();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(activeTaskIdProvider);
    if (id == null) return const SizedBox.shrink();
    final tasks = ref.watch(tasksProvider).valueOrNull ?? const <TaskRow>[];
    TaskRow? task;
    for (final t in tasks) {
      if (t.id == id) task = t;
    }
    if (task == null) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        child: Row(
          children: [
            const Icon(Icons.task_alt_rounded),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                l10n.workingOn(task.title),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: () =>
                  ref.read(activeTaskIdProvider.notifier).set(null),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends ConsumerWidget {
  const _InfoCard();

  Future<void> _rename(
      BuildContext context, WidgetRef ref, String current) async {
    final ns = NewStrings.of(context);
    final c = TextEditingController(text: current);
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ns.t('renameSession')),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 40,
          decoration: InputDecoration(hintText: ns.t('sessionNameHint')),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: Text(ns.t('save')),
          ),
        ],
      ),
    );
    if (r != null) {
      await ref.read(activeSessionNameProvider.notifier).set(r);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final snap = ref.watch(timerControllerProvider);
    final studyName = ref.watch(studyNameProvider);
    final nowMs = ref.watch(timerClockProvider).valueOrNull ??
        DateTime.now().millisecondsSinceEpoch;

    final seg = snap.segment;
    final next = snap.nextSegment;
    final nextText = next == null
        ? l10n.lastSession
        : l10n.nextSession(
            segmentTitle(l10n, next.type, studyName),
            l10n.minutesShort((next.durationMs / 60000).round()),
          );
    final overall = snap.plan.length == 0
        ? 0.0
        : ((snap.segmentIndex + snap.progress(nowMs)) / snap.plan.length)
            .clamp(0.0, 1.0);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Chip(label: Text(statusText(l10n, snap))),
          const SizedBox(height: 12),
          Text(
            l10n.currentSession,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  segmentTitle(l10n, seg.type, studyName),
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              if (seg.isStudy)
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _rename(context, ref, studyName ?? ''),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(nextText, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 8),
          Text(
            '${l10n.sessionProgress(seg.session, snap.config.sessionsBeforeLongBreak)}'
            ' · ${l10n.cycleProgress(seg.cycle, snap.config.cycles)}',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 12),
          FlatProgressBar(value: overall, height: 8),
        ],
      ),
    );
  }
}

class _Controls extends ConsumerWidget {
  const _Controls();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final snap = ref.watch(timerControllerProvider);
    final strict = ref.watch(strictLockedProvider);
    final c = ref.read(timerControllerProvider.notifier);

    Widget filled(IconData icon, String text, VoidCallback? onPressed) =>
        FilledButton.icon(
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(text),
        );
    Widget outlined(IconData icon, String text, VoidCallback? onPressed) =>
        OutlinedButton.icon(
          onPressed: onPressed,
          icon: Icon(icon),
          label: Text(text),
        );

    final buttons = <Widget>[];
    switch (snap.status) {
      case TimerStatus.idle:
        buttons.add(filled(
            Icons.play_arrow_rounded, l10n.actionStart, () => c.start()));
      case TimerStatus.running:
        buttons.addAll([
          filled(Icons.pause_rounded, l10n.actionPause,
              strict ? null : c.pause),
          outlined(Icons.replay_rounded, l10n.actionRestart,
              strict ? null : c.restart),
          outlined(Icons.skip_next_rounded, l10n.actionSkip,
              strict ? null : c.skip),
          outlined(Icons.stop_rounded, l10n.actionStop,
              strict ? null : () => c.stop()),
        ]);
      case TimerStatus.paused:
        buttons.add(filled(
          Icons.play_arrow_rounded,
          snap.awaitingNext ? l10n.actionStartNext : l10n.actionResume,
          c.resume,
        ));
        if (!snap.awaitingNext) {
          buttons.add(
              outlined(Icons.replay_rounded, l10n.actionRestart, c.restart));
        }
        buttons.addAll([
          outlined(Icons.skip_next_rounded, l10n.actionSkip, c.skip),
          outlined(Icons.stop_rounded, l10n.actionStop, () => c.stop()),
        ]);
    }

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.center,
      children: buttons,
    );
  }
}
