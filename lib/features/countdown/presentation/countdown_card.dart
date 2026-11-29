import 'dart:io';
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/app_database.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../pomodoro/data/timer_controller.dart';
import '../../tasks/presentation/task_style.dart';
import '../data/countdown_providers.dart';
import '../domain/countdown_math.dart';

class CountdownCard extends ConsumerWidget {
  const CountdownCard({super.key, required this.event});

  final CountdownRow event;

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, AppLocalizations l10n) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l10n.deleteEventQ),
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
    if (ok == true) {
      await ref.read(countdownRepositoryProvider).delete(event.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    // Repaint with the timer clock (four times per second).
    ref.watch(timerClockProvider);
    final r = remainingUntil(event.targetAt, DateTime.now());
    final base = Color(event.colorValue);
    final photo = event.backgroundPath;
    final hasPhoto = photo != null && photo.isNotEmpty;

    String two(int v) => v.toString().padLeft(2, '0');

    Widget unit(int value, String label) => Expanded(
          child: Column(
            children: [
              Text(
                two(value),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ],
          ),
        );

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: hasPhoto
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [base, Color.lerp(base, Colors.black, 0.45)!],
              ),
        color: hasPhoto ? Colors.black : null,
        image: hasPhoto
            ? DecorationImage(
                image: FileImage(File(photo)),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(
                  Colors.black.withValues(alpha: 0.5),
                  BlendMode.darken,
                ),
                onError: (_, __) {},
              )
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/countdown-editor', extra: event.id),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 8, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.flag_rounded,
                      size: 18,
                      color: priorityColor(event.importance),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        event.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        event.isFavorite
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        color: Colors.white,
                      ),
                      onPressed: () => ref
                          .read(countdownRepositoryProvider)
                          .setFavorite(event.id, !event.isFavorite),
                    ),
                    PopupMenuButton<String>(
                      iconColor: Colors.white,
                      onSelected: (v) {
                        if (v == 'edit') {
                          context.push('/countdown-editor', extra: event.id);
                        } else {
                          _confirmDelete(context, ref, l10n);
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                            value: 'edit', child: Text(l10n.editEvent)),
                        PopupMenuItem(
                            value: 'delete', child: Text(l10n.actionDelete)),
                      ],
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Text(
                    formatDateTime(context, event.targetAt),
                    style: const TextStyle(color: Colors.white70),
                  ),
                ),
                const SizedBox(height: 14),
                if (r.passed)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Text(
                      l10n.eventPassed,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Row(
                      children: [
                        unit(r.days, l10n.unitDays),
                        unit(r.hours, l10n.unitHours),
                        unit(r.minutes, l10n.unitMinutes),
                        unit(r.seconds, l10n.unitSeconds),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
