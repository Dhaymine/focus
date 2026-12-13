import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/responsive.dart';
import '../../../core/database/app_database.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/add_action_button.dart';
import '../../../shared/widgets/responsive_grid.dart';
import '../data/countdown_providers.dart';
import 'countdown_card.dart';

/// Upcoming events first (favorites on top, then nearest), then passed ones.
List<CountdownRow> orderCountdowns(List<CountdownRow> all, DateTime now) {
  final upcoming = all.where((c) => c.targetAt.isAfter(now)).toList()
    ..sort((a, b) {
      if (a.isFavorite != b.isFavorite) return a.isFavorite ? -1 : 1;
      return a.targetAt.compareTo(b.targetAt);
    });
  final passed = all.where((c) => !c.targetAt.isAfter(now)).toList()
    ..sort((a, b) => b.targetAt.compareTo(a.targetAt));
  return [...upcoming, ...passed];
}

class CountdownScreen extends ConsumerWidget {
  const CountdownScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final all =
        ref.watch(countdownsProvider).valueOrNull ?? const <CountdownRow>[];
    final events = orderCountdowns(all, DateTime.now());

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: AddActionButton(
        label: l10n.addEvent,
        onPressed: () => context.push('/countdown-editor'),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: DesktopLayout.maxContentWidth(context, 1100),
          ),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
            children: [
              if (events.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Column(
                    children: [
                      Icon(Icons.event_rounded, size: 48, color: muted),
                      const SizedBox(height: 12),
                      Text(
                        l10n.noEvents,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.noEventsHint,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ResponsiveGrid(
                  minItemWidth: 340,
                  children: [
                    for (final e in events)
                      CountdownCard(key: ValueKey(e.id), event: e),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
