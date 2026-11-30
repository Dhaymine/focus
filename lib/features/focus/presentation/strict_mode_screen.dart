import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/new_strings.dart';
import '../../../core/localization/ui_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_body.dart';
import '../data/focus_blocker.dart';
import '../data/focus_settings_controller.dart';
import '../data/strict.dart';
import 'math_challenge_dialog.dart';

class StrictModeScreen extends ConsumerWidget {
  const StrictModeScreen({super.key});

  /// One button: turning on is immediate, turning off needs the challenge.
  Future<void> _toggle(BuildContext context, WidgetRef ref, bool turnOn) async {
    final ctl = ref.read(focusSettingsProvider.notifier);
    if (turnOn) {
      await ctl.setStrict(true);
      return;
    }
    final passed = await showMathChallenge(context);
    if (passed) await ctl.setStrict(false);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ns = NewStrings.of(context);
    final ui = UiStrings.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final settings = ref.watch(focusSettingsProvider);
    final locked = ref.watch(strictLockedProvider);
    final status = ref.watch(focusBlockerProvider);
    final ctl = ref.read(focusSettingsProvider.notifier);
    final on = settings.strictMode;

    return Scaffold(
      appBar: AppBar(title: Text(ns.t('strictTitle'))),
      body: PageBody(
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      on ? Icons.lock_rounded : Icons.lock_open_rounded,
                      color: on ? theme.colorScheme.primary : muted,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        on ? ui.t('strictOnLabel') : ui.t('strictOffLabel'),
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  on
                      ? '${ns.t('strictEnableDesc')}\n${ns.t('mathNeeded')}'
                      : ns.t('strictEnableDesc'),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: on
                      ? FilledButton.tonalIcon(
                          onPressed:
                              locked ? null : () => _toggle(context, ref, false),
                          icon: const Icon(Icons.lock_open_rounded),
                          label: Text(ui.t('strictTapOff')),
                        )
                      : FilledButton.icon(
                          onPressed: () => _toggle(context, ref, true),
                          icon: const Icon(Icons.lock_rounded),
                          label: Text(ui.t('strictTapOn')),
                        ),
                ),
                if (locked) ...[
                  const SizedBox(height: 8),
                  Text(
                    ui.t('strictLockedNow'),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
              ],
            ),
          ),
          if (Platform.isAndroid) ...[
            const SizedBox(height: 16),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: SwitchListTile(
                title: Text(ns.t('strictSettings')),
                subtitle: Text(ns.t('strictSettingsDesc')),
                value: settings.strictLockSettings,
                onChanged: locked ? null : ctl.setStrictLockSettings,
              ),
            ),
          ],
          if (Platform.isAndroid && on && !status.lockReady) ...[
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ns.t('lockNeedTitle'),
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(ns.t('lockNeedBody')),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed:
                        ref.read(focusBlockerProvider.notifier).openLockSettings,
                    child: Text(ns.t('lockEnable')),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            ns.t('strictNote'),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
