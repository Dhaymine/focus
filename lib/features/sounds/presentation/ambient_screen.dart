import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_body.dart';
import '../data/ambient_controller.dart';
import '../data/ambient_sounds.dart';

class AmbientScreen extends ConsumerWidget {
  const AmbientScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final state = ref.watch(ambientProvider);
    final ctl = ref.read(ambientProvider.notifier);

    String name(String id) => switch (id) {
          'rain' => l10n.ambRain,
          'thunder' => l10n.ambThunder,
          'forest' => l10n.ambForest,
          'ocean' => l10n.ambOcean,
          'fire' => l10n.ambFire,
          'white' => l10n.ambWhite,
          'library' => l10n.ambLibrary,
          _ => id,
        };

    IconData icon(String id) => switch (id) {
          'rain' => Icons.water_drop_rounded,
          'thunder' => Icons.thunderstorm_rounded,
          'forest' => Icons.park_rounded,
          'ocean' => Icons.waves_rounded,
          'fire' => Icons.local_fire_department_rounded,
          'white' => Icons.graphic_eq_rounded,
          'library' => Icons.local_library_rounded,
          _ => Icons.music_note_rounded,
        };

    return Scaffold(
      appBar: AppBar(title: Text(l10n.ambientSounds)),
      body: PageBody(
        children: [
          if (state.active.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: OutlinedButton.icon(
                  onPressed: ctl.stopAll,
                  icon: const Icon(Icons.stop_rounded),
                  label: Text(l10n.stopAllAmbient),
                ),
              ),
            ),
          for (final id in AmbientSounds.ids)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(
                          icon(id),
                          color: state.active.contains(id)
                              ? theme.colorScheme.primary
                              : muted,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            name(id),
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Switch(
                          value: state.active.contains(id),
                          onChanged: (_) async {
                            final ok = await ctl.toggle(id);
                            if (!ok && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l10n.ambientFailed)),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    Slider(
                      value: state.volumeOf(id),
                      onChanged: (v) => ctl.setVolume(id, v),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 4),
          Text(
            l10n.ambientNote,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
