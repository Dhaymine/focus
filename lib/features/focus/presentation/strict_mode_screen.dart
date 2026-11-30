import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/new_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_body.dart';
import '../data/focus_blocker.dart';
import '../data/focus_settings_controller.dart';
import '../data/strict.dart';

class StrictModeScreen extends ConsumerWidget {
  const StrictModeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ns = NewStrings.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final settings = ref.watch(focusSettingsProvider);
    final locked = ref.watch(strictLockedProvider);
    final status = ref.watch(focusBlockerProvider);
    final ctl = ref.read(focusSettingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(ns.t('strictTitle'))),
      body: PageBody(
        children: [
          if (locked) ...[
            AppCard(
              child: Row(
                children: [
                  const Icon(Icons.lock_rounded),
                  const SizedBox(width: 12),
                  Expanded(child: Text(ns.t('strictRunning'))),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(ns.t('strictEnable')),
                  subtitle: Text(ns.t('strictEnableDesc')),
                  value: settings.strictMode,
                  onChanged: locked ? null : ctl.setStrict,
                ),
                if (Platform.isAndroid)
                  SwitchListTile(
                    title: Text(ns.t('strictSettings')),
                    subtitle: Text(ns.t('strictSettingsDesc')),
                    value: settings.strictLockSettings,
                    onChanged: locked ? null : ctl.setStrictLockSettings,
                  ),
              ],
            ),
          ),
          if (Platform.isAndroid &&
              settings.strictMode &&
              !status.lockReady) ...[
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
