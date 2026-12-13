import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/extra_strings.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../core/localization/ui_strings.dart';
import '../../../core/services/app_settings.dart';
import '../../../core/services/data_reset.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/language_selector.dart';
import '../../../shared/widgets/page_body.dart';
import '../../../shared/widgets/palette_selector.dart';
import '../../../shared/widgets/theme_mode_selector.dart';
import '../../sync/presentation/sync_screen.dart';
import '../../updates/data/update_controller.dart';
import '../../updates/domain/release_info.dart';
import '../../updates/presentation/updates_screen.dart';
import '../../sync/presentation/sync_strings.dart';

Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String action,
}) async {
  final theme = Theme.of(context);
  final r = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      icon: Icon(
        Icons.warning_amber_rounded,
        color: theme.colorScheme.error,
        size: 36,
      ),
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return r == true;
}

/// Two confirmations, then the erase.
Future<void> _eraseFlow(BuildContext context, WidgetRef ref) async {
  final x = ExtraStrings.of(context);
  final first = await _confirm(
    context,
    title: x.t('warn1Title'),
    body: x.t('warn1Body'),
    action: x.t('continue'),
  );
  if (!first || !context.mounted) return;
  final second = await _confirm(
    context,
    title: x.t('warn2Title'),
    body: x.t('warn2Body'),
    action: x.t('eraseNow'),
  );
  if (!second || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  final router = GoRouter.of(context);
  final navigator = Navigator.of(context);

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: Center(
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(width: 16),
                Text(x.t('resetBusy')),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  String? error;
  try {
    await resetAllData(ref);
  } catch (e) {
    error = '$e';
  }
  navigator.pop();
  router.go('/home');
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        error == null ? x.t('resetDone') : x.t('resetFailed', {'e': error}),
      ),
      duration: const Duration(seconds: 6),
    ),
  );
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final sync = SyncStrings.of(context);
    final x = ExtraStrings.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);
    final preset = ref.watch(paletteProvider);
    final ui = UiStrings.of(context);
    final updateAvailable = ref.watch(updateProvider).hasUpdate;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: PageBody(
        children: [
          AppCard(
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => const SyncScreen())),
            child: Row(
              children: [
                const Icon(Icons.cloud_sync_rounded),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sync.t('title'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        sync.t('subtitle'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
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
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const UpdatesScreen()),
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.system_update_alt_rounded),
                    // Red dot only while a newer release exists.
                    if (updateAvailable)
                      PositionedDirectional(
                        top: -2,
                        end: -3,
                        child: Container(
                          key: const ValueKey('update-dot'),
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: theme.colorScheme.surface,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ui.t('updTitle'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        updateAvailable
                            ? ui.t('updAvailable')
                            : ui.t('updSubtitle'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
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
                Text(
                  l10n.theme,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                ThemeModeSelector(
                  value: themeMode,
                  onChanged: (mode) =>
                      ref.read(themeModeProvider.notifier).setThemeMode(mode),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ui.t('paletteTitle'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  ui.t('paletteDesc'),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                const SizedBox(height: 12),
                PaletteSelector(
                  value: preset,
                  onChanged: (p) =>
                      ref.read(paletteProvider.notifier).setPalette(p),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.language,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                LanguageSelector(
                  value: locale,
                  systemLabel: l10n.systemDefault,
                  onChanged: (l) =>
                      ref.read(localeProvider.notifier).setLocale(l),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  x.t('dataTitle'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  x.t('resetDesc'),
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                    side: BorderSide(color: theme.colorScheme.error),
                  ),
                  onPressed: () => _eraseFlow(context, ref),
                  icon: const Icon(Icons.delete_forever_rounded),
                  label: Text(x.t('resetButton')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Row(
              children: [
                // The application icon itself (same asset as the installed icon).
                Image.asset(
                  AppLogo.asset,
                  width: 52,
                  height: 52,
                  filterQuality: FilterQuality.high,
                  semanticLabel: 'FOCUS',
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'FOCUS',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(x.t('devBy'), style: theme.textTheme.bodyMedium),
                      Text(
                        x.t('version', {'v': kAppVersion}),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
