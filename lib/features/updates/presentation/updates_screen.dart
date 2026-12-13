import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/localization/ui_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_body.dart';
import '../data/update_controller.dart';
import '../data/update_service.dart';
import '../domain/release_info.dart';
import 'release_notes.dart';

/// Opens the official website; overridable in tests.
typedef UrlOpener = Future<bool> Function(Uri url);

final urlOpenerProvider = Provider<UrlOpener>(
  (ref) =>
      (url) => launchUrl(url, mode: LaunchMode.externalApplication),
);

/// Settings → Manage Updates.
class UpdatesScreen extends ConsumerStatefulWidget {
  const UpdatesScreen({super.key});

  @override
  ConsumerState<UpdatesScreen> createState() => _UpdatesScreenState();
}

class _UpdatesScreenState extends ConsumerState<UpdatesScreen> {
  @override
  void initState() {
    super.initState();
    // Opening the page refreshes the state (the notes always come from the
    // actual release, never from a stored copy).
    Future.microtask(() {
      if (mounted) ref.read(updateProvider.notifier).check();
    });
  }

  Future<void> _download() async {
    final ui = UiStrings.of(context);
    final site = ref.read(updateConfigProvider).siteUrl;
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    if (site.isNotEmpty) {
      try {
        ok = await ref.read(urlOpenerProvider)(Uri.parse(site));
      } catch (_) {
        ok = false;
      }
    }
    if (!ok)
      messenger.showSnackBar(SnackBar(content: Text(ui.t('updOpenFail'))));
  }

  @override
  Widget build(BuildContext context) {
    final ui = UiStrings.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final state = ref.watch(updateProvider);
    final checking = state.status == UpdateStatus.checking;

    final Widget status = state.hasUpdate
        ? _Available(release: state.release!, onDownload: _download)
        : switch (state.status) {
            UpdateStatus.upToDate => _Message(
              icon: Icons.check_circle_rounded,
              text: ui.t('updUpToDate'),
            ),
            UpdateStatus.error => _Message(
              icon: Icons.cloud_off_rounded,
              text: ui.t('updError'),
            ),
            UpdateStatus.notConfigured => _Message(
              icon: Icons.info_outline_rounded,
              text: ui.t('updNotConfigured'),
            ),
            _ => const SizedBox.shrink(),
          };

    return Scaffold(
      appBar: AppBar(title: Text(ui.t('updTitle'))),
      body: PageBody(
        children: [
          AppCard(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                Text(
                  ui.t('updCurrent', {'v': displayVersion(kAppVersion)}),
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('check-updates'),
                  onPressed: checking
                      ? null
                      : () => ref.read(updateProvider.notifier).check(),
                  icon: checking
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh_rounded),
                  label: Text(ui.t('updCheck')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          status,
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Available extends StatelessWidget {
  const _Available({required this.release, required this.onDownload});

  final ReleaseInfo release;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final ui = UiStrings.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final hasNotes = release.body.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ui.t('updAvailable'),
                key: const ValueKey('update-available'),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                ui.t('updVersion', {'v': displayVersion(release.version)}),
                key: const ValueKey('update-version'),
                style: theme.textTheme.titleMedium?.copyWith(color: muted),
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
                ui.t('updWhatsNew'),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              if (hasNotes)
                ReleaseNotes(body: release.body)
              else
                Text(
                  ui.t('updNoNotes'),
                  style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                ),
              const SizedBox(height: 20),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.icon(
                  key: const ValueKey('download-update'),
                  onPressed: onDownload,
                  icon: const Icon(Icons.download_rounded),
                  label: Text(ui.t('updDownload')),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
