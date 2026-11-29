import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/generated/app_localizations.dart';
import '../../../core/services/mini_window_controller.dart';
import '../../countdown/data/countdown_providers.dart';
import '../../countdown/domain/countdown_math.dart';
import '../data/timer_controller.dart';
import '../domain/timer_snapshot.dart';
import 'timer_view.dart';

/// Compact timer shown instead of the app while the mini window is active.
///
/// It is drawn outside the Navigator, so there is no Overlay: never use a
/// Tooltip (or tooltip: on a button) here, hovering it would crash the page.
class MiniWindow extends ConsumerWidget {
  const MiniWindow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final snap = ref.watch(timerControllerProvider);
    final c = ref.read(timerControllerProvider.notifier);
    final upcoming = ref.watch(upcomingCountdownsProvider);
    ref.watch(timerClockProvider);

    final IconData icon;
    final VoidCallback action;
    switch (snap.status) {
      case TimerStatus.idle:
        icon = Icons.play_arrow_rounded;
        action = () => c.start();
      case TimerStatus.running:
        icon = Icons.pause_rounded;
        action = c.pause;
      case TimerStatus.paused:
        icon = Icons.play_arrow_rounded;
        action = c.resume;
    }

    String? nextLine;
    if (upcoming.isNotEmpty) {
      final e = upcoming.first;
      final r = remainingUntil(e.targetAt, DateTime.now());
      nextLine =
          '${e.title} · ${r.days} ${l10n.unitDays} ${r.hours} ${l10n.unitHours}';
    }

    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          children: [
            const Expanded(child: LiveTimerView(borderRadius: 16)),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton.filled(onPressed: action, icon: Icon(icon)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    nextLine ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                Semantics(
                  label: l10n.expandWindow,
                  button: true,
                  child: IconButton(
                    icon: const Icon(Icons.open_in_full_rounded),
                    onPressed: () =>
                        ref.read(miniWindowProvider.notifier).setMini(false),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
