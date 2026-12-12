import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/database_provider.dart';
import '../../../core/localization/regional.dart';
import '../../../core/services/preferences_provider.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_body.dart';
import '../data/backup_service.dart';
import '../data/sync_controller.dart';
import '../data/sync_store.dart';
import '../domain/sync_models.dart';
import 'sync_strings.dart';

class SyncScreen extends ConsumerStatefulWidget {
  const SyncScreen({super.key});

  @override
  ConsumerState<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends ConsumerState<SyncScreen> {
  final _url = TextEditingController();
  final _key = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _backupBusy = false;
  String? _backupMessage;
  bool _backupError = false;

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  BackupService _backup() => BackupService(
    SyncStore(ref.read(appDatabaseProvider)),
    ref.read(sharedPreferencesProvider),
  );

  Future<void> _export() async {
    final t = SyncStrings.of(context);
    setState(() => _backupBusy = true);
    try {
      final path = await _backup().export();
      if (!mounted) return;
      setState(() {
        _backupMessage = path == null ? null : t.t('exported');
        _backupError = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _backupMessage = '${t.t('errBackup')}: $e';
          _backupError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  Future<void> _import() async {
    final t = SyncStrings.of(context);
    setState(() => _backupBusy = true);
    try {
      final n = await _backup().import();
      if (!mounted) return;
      setState(() {
        _backupMessage = n == null ? null : t.t('restored', {'n': '$n'});
        _backupError = false;
      });
    } on BackupFormatException {
      if (mounted) {
        setState(() {
          _backupMessage = t.t('errRestoreInvalid');
          _backupError = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _backupMessage = '${t.t('errBackup')}: $e';
          _backupError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _backupBusy = false);
    }
  }

  String? _errorText(SyncState s, SyncStrings t) {
    final code = s.errorCode;
    if (code == null) return null;
    final base = switch (code) {
      'url' => t.t('errUrl'),
      'fields' => t.t('errFields'),
      'secure' => t.t('errSecure'),
      'auth' => t.t('errAuth'),
      _ => t.t('errSync'),
    };
    return s.detail == null ? base : '$base: ${s.detail}';
  }

  @override
  Widget build(BuildContext context) {
    final t = SyncStrings.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final locale = Localizations.localeOf(context).toString();
    final s = ref.watch(syncControllerProvider);
    final ctl = ref.read(syncControllerProvider.notifier);

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final error = _errorText(s, t);
    final lastSync = s.lastSyncMs == null
        ? t.t('never')
        : t.t('lastSync', {
            'time': localizeDigits(
              locale,
              DateFormat.yMMMd(locale)
                  .add_Hm()
                  .format(DateTime.fromMillisecondsSinceEpoch(s.lastSyncMs!)),
            ),
          });

    final Widget cloud;
    if (!s.configured) {
      cloud = AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading(t.t('serverTitle')),
            Text(
              t.t('serverHelp'),
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _url,
              onChanged: (_) => ctl.clearError(),
              keyboardType: TextInputType.url,
              decoration: InputDecoration(labelText: t.t('url')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _key,
              onChanged: (_) => ctl.clearError(),
              decoration: InputDecoration(labelText: t.t('anon')),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => ctl.saveConfig(_url.text, _key.text),
              child: Text(t.t('saveServer')),
            ),
          ],
        ),
      );
    } else if (!s.signedIn) {
      cloud = AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading(t.t('accountTitle')),
            TextField(
              controller: _email,
              onChanged: (_) => ctl.clearError(),
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: t.t('email')),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              onChanged: (_) => ctl.clearError(),
              obscureText: true,
              decoration: InputDecoration(labelText: t.t('password')),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                FilledButton(
                  onPressed: s.busy
                      ? null
                      : () => ctl.signIn(_email.text, _password.text),
                  child: Text(t.t('signIn')),
                ),
                OutlinedButton(
                  onPressed: s.busy
                      ? null
                      : () => ctl.signUp(_email.text, _password.text),
                  child: Text(t.t('createAccount')),
                ),
                TextButton(
                  onPressed: ctl.clearConfig,
                  child: Text(t.t('changeServer')),
                ),
              ],
            ),
          ],
        ),
      );
    } else {
      cloud = AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading(t.t('accountTitle')),
            Text(t.t('signedInAs', {'email': s.email ?? ''})),
            const SizedBox(height: 4),
            Text(
              lastSync,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: s.busy ? null : ctl.syncNow,
                  icon: const Icon(Icons.sync_rounded),
                  label: Text(s.busy ? t.t('syncing') : t.t('syncNow')),
                ),
                OutlinedButton(
                  onPressed: s.busy ? null : ctl.signOut,
                  child: Text(t.t('signOut')),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t.t('auto')),
              subtitle: Text(t.t('autoDesc')),
              value: s.autoSync,
              onChanged: ctl.setAuto,
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(t.t('title'))),
      body: PageBody(
        children: [
          Text(
            t.t('intro'),
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
          const SizedBox(height: 16),
          cloud,
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(error, style: TextStyle(color: theme.colorScheme.error)),
          ],
          if (s.info == 'ok') ...[
            const SizedBox(height: 12),
            Text(
              t.t('syncOk', {'pulled': '${s.pulled}', 'pushed': '${s.pushed}'}),
            ),
          ],
          if (s.info == 'confirm') ...[
            const SizedBox(height: 12),
            Text(t.t('confirmEmail')),
          ],
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(t.t('backupTitle')),
                Text(
                  t.t('backupDesc'),
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _backupBusy ? null : _export,
                      icon: const Icon(Icons.download_rounded),
                      label: Text(t.t('export')),
                    ),
                    OutlinedButton.icon(
                      onPressed: _backupBusy ? null : _import,
                      icon: const Icon(Icons.upload_file_rounded),
                      label: Text(t.t('import')),
                    ),
                  ],
                ),
                if (_backupMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _backupMessage!,
                    style: _backupError
                        ? TextStyle(color: theme.colorScheme.error)
                        : null,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(
            t.t('privacy'),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 8),
          Text(
            t.t('reminderNote'),
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
