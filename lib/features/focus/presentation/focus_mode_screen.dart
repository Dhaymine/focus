import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/localization/generated/app_localizations.dart';
import '../../../core/localization/new_strings.dart';
import '../../../core/localization/ui_strings.dart';
import '../../../shared/validation/required_text.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_body.dart';
import '../data/blocking_provider.dart';
import '../data/blocking_service.dart';
import '../data/focus_blocker.dart';
import '../data/focus_settings_controller.dart';
import '../data/strict.dart';
import 'strict_mode_screen.dart';

class FocusModeScreen extends ConsumerWidget {
  const FocusModeScreen({super.key});

  String _problemText(AppLocalizations l10n, BlockProblem p) => switch (p) {
        BlockProblem.vpnPermission => l10n.problemVpnPermission,
        BlockProblem.applyFailed => l10n.problemApplyFailed,
        BlockProblem.noApps => l10n.problemNoApps,
      };

  Future<String?> _askName(
      BuildContext context, AppLocalizations l10n, String initial) async {
    final ui = UiStrings.of(context);
    final c = TextEditingController(text: initial);
    var showError = false;
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          // A blank name keeps the dialog open with an error instead of
          // silently discarding what the user did.
          void submit() {
            if (!hasText(c.text)) {
              setLocal(() => showError = true);
              return;
            }
            Navigator.pop(ctx, c.text);
          }

          return AlertDialog(
            title: Text(l10n.profileName),
            content: TextField(
              controller: c,
              autofocus: true,
              onChanged: (_) {
                if (showError) setLocal(() {});
              },
              onSubmitted: (_) => submit(),
              decoration: InputDecoration(
                errorText:
                    showError && !hasText(c.text) ? ui.t('ttErrName') : null,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
              ),
              FilledButton(
                onPressed: submit,
                child: Text(l10n.actionSave),
              ),
            ],
          );
        },
      ),
    );
    final t = r?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  Future<bool> _confirmDelete(
      BuildContext context, AppLocalizations l10n) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(l10n.deleteProfileQ),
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
    return ok == true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ns = NewStrings.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final service = ref.watch(blockingServiceProvider);
    final settings = ref.watch(focusSettingsProvider);
    final status = ref.watch(focusBlockerProvider);
    final strictLocked = ref.watch(strictLockedProvider);
    final ctl = ref.read(focusSettingsProvider.notifier);
    final blocker = ref.read(focusBlockerProvider.notifier);
    // Profiles cannot be changed while strict mode is blocking.
    final locked = strictLocked || (settings.strictMode && status.active);

    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            text,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        );

    if (!service.supported) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.focusModeTitle)),
        body: PageBody(children: [
          AppCard(
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded),
                const SizedBox(width: 12),
                Expanded(child: Text(l10n.noteIos)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(child: Text(ns.t('iosNote'))),
        ]),
      );
    }

    final note = Platform.isAndroid
        ? l10n.noteAndroid
        : Platform.isLinux
            ? ns.t('linuxNote')
            : l10n.noteWindows;
    final until = status.manualUntilMs;
    final needLock =
        Platform.isAndroid && settings.lockApps && !status.lockReady;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.focusModeTitle)),
      body: PageBody(
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      status.active
                          ? Icons.shield_rounded
                          : Icons.shield_outlined,
                      color: status.active ? theme.colorScheme.primary : muted,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        status.active
                            ? l10n.blockStatusActive
                            : l10n.blockStatusInactive,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                if (locked) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.lock_rounded, size: 18),
                      const SizedBox(width: 8),
                      Expanded(child: Text(ns.t('strictRunning'))),
                    ],
                  ),
                ],
                if (until != null) ...[
                  const SizedBox(height: 8),
                  Text(l10n.manualBlockUntil(DateFormat.Hm().format(
                      DateTime.fromMillisecondsSinceEpoch(until)))),
                  if (!settings.strictMode) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: blocker.stopManual,
                      child: Text(l10n.stopBlocking),
                    ),
                  ],
                ],
                if (status.problem != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _problemText(l10n, status.problem!),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  if (status.problem != BlockProblem.noApps) ...[
                    const SizedBox(height: 8),
                    FilledButton.tonal(
                      onPressed: blocker.retry,
                      child: Text(l10n.actionRetry),
                    ),
                  ],
                ],
              ],
            ),
          ),
          if (needLock) ...[
            const SizedBox(height: 16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  heading(ns.t('lockNeedTitle')),
                  Text(ns.t('lockNeedBody')),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: blocker.openLockSettings,
                    child: Text(ns.t('lockEnable')),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          AppCard(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                  builder: (_) => const StrictModeScreen()),
            ),
            child: Row(
              children: [
                Icon(settings.strictMode
                    ? Icons.lock_rounded
                    : Icons.lock_open_rounded),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ns.t('strictTitle'),
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        ns.t('strictSub'),
                        style:
                            theme.textTheme.bodySmall?.copyWith(color: muted),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded, size: 16),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(l10n.blockProfiles),
                if (settings.profiles.isEmpty)
                  Text(
                    l10n.noProfiles,
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                for (final p in settings.profiles)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      p.id == settings.activeProfileId
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: p.id == settings.activeProfileId
                          ? theme.colorScheme.primary
                          : muted,
                    ),
                    title: Text(p.name),
                    subtitle: Text(
                      '${l10n.appsCount(p.apps.length)} · '
                      '${ns.t('sitesCount', {'n': '${p.sites.length}'})}',
                    ),
                    onTap: locked ? null : () => ctl.setActive(p.id),
                    trailing: PopupMenuButton<String>(
                      enabled: !locked,
                      onSelected: (v) async {
                        if (v == 'apps') {
                          context.push('/focus-apps', extra: p.id);
                        } else if (v == 'rename') {
                          final n = await _askName(context, l10n, p.name);
                          if (n != null) await ctl.renameProfile(p.id, n);
                        } else if (v == 'delete') {
                          if (await _confirmDelete(context, l10n)) {
                            await ctl.deleteProfile(p.id);
                          }
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                            value: 'apps', child: Text(l10n.editApps)),
                        PopupMenuItem(
                            value: 'rename', child: Text(l10n.renameProfile)),
                        PopupMenuItem(
                            value: 'delete', child: Text(l10n.actionDelete)),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: locked
                      ? null
                      : () async {
                          final n = await _askName(context, l10n, '');
                          if (n == null) return;
                          final id = await ctl.addProfile(n);
                          if (context.mounted) {
                            context.push('/focus-apps', extra: id);
                          }
                        },
                  icon: const Icon(Icons.add_rounded),
                  label: Text(l10n.newProfile),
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
                  title: Text(l10n.autoBlockPomodoro),
                  subtitle: Text(l10n.autoBlockPomodoroDesc),
                  value: settings.autoWithPomodoro || settings.strictMode,
                  onChanged:
                      (settings.strictMode || locked) ? null : ctl.setAuto,
                ),
                SwitchListTile(
                  title: Text(ns.t('lockAppsTitle')),
                  subtitle: Text(ns.t('lockAppsDesc')),
                  value: settings.lockApps,
                  onChanged: locked ? null : ctl.setLockApps,
                ),
                if (Platform.isAndroid)
                  SwitchListTile(
                    title: Text(l10n.blockBreaksToo),
                    value: settings.blockBreaks,
                    onChanged: locked ? null : ctl.setBlockBreaks,
                  )
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Text(
                      l10n.blockBreaksWindows,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(l10n.blockNow),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in const [15, 30, 60, 90])
                      ActionChip(
                        label: Text(l10n.minutesShort(m)),
                        onPressed: () => blocker.startManual(m),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(note, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
          const SizedBox(height: 8),
          Text(
            Platform.isWindows
                ? ns.t('winLockNote')
                : Platform.isLinux
                    ? ns.t('linuxLockNote')
                    : ns.t('sitesNote'),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
