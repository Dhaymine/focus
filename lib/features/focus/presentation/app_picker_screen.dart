import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;

import '../../../core/localization/generated/app_localizations.dart';
import '../../../core/localization/new_strings.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_body.dart';
import '../data/blocking_provider.dart';
import '../data/focus_settings_controller.dart';
import '../domain/focus_models.dart';

/// Android and Linux: pick installed apps. Windows: pick .exe programs.
/// Both: a list of websites to block.
class AppPickerScreen extends ConsumerStatefulWidget {
  const AppPickerScreen({super.key, required this.profileId});

  final String profileId;

  @override
  ConsumerState<AppPickerScreen> createState() => _AppPickerScreenState();
}

class _AppPickerScreenState extends ConsumerState<AppPickerScreen> {
  final Map<String, BlockedApp> _selected = {};
  final List<String> _sites = [];
  final _siteCtl = TextEditingController();
  bool _siteError = false;
  List<BlockedApp>? _installed;
  bool _loading = false;
  bool _failed = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    final profiles = ref.read(focusSettingsProvider).profiles;
    for (final profile in profiles) {
      if (profile.id == widget.profileId) {
        for (final a in profile.apps) {
          _selected[a.id] = a;
        }
        _sites.addAll(profile.sites);
      }
    }
    if (_listMode) _loadApps();
  }

  @override
  void dispose() {
    _siteCtl.dispose();
    super.dispose();
  }

  /// Android (packages) and Linux (desktop entries) list what is installed.
  bool get _listMode => Platform.isAndroid || Platform.isLinux;

  Future<void> _loadApps() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final apps = await ref.read(blockingServiceProvider).installedApps();
      if (!mounted) return;
      setState(() {
        _installed = apps;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _loading = false;
      });
    }
  }

  Future<void> _addExe() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['exe'],
    );
    final path = res?.files.first.path;
    if (path == null) return;
    setState(() {
      _selected[path] =
          BlockedApp(id: path, name: p.basenameWithoutExtension(path));
    });
  }

  void _addSite() {
    final n = normalizeSite(_siteCtl.text);
    if (n == null) {
      setState(() => _siteError = true);
      return;
    }
    setState(() {
      _siteError = false;
      if (!_sites.contains(n)) _sites.add(n);
      _siteCtl.clear();
    });
  }

  Future<void> _save() async {
    await ref.read(focusSettingsProvider.notifier).setItems(
          widget.profileId,
          _selected.values.toList(),
          List<String>.of(_sites),
        );
    if (mounted) context.pop();
  }

  Widget _appsTab(AppLocalizations l10n, Color muted, ThemeData theme) {
    if (_listMode) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      if (_failed || _installed == null) {
        return Center(child: Text(l10n.appsLoadFailed));
      }
      final q = _query.toLowerCase();
      final list = _installed!
          .where((a) =>
              q.isEmpty ||
              a.name.toLowerCase().contains(q) ||
              a.id.toLowerCase().contains(q))
          .toList();
      return Column(
        children: [
          if (Platform.isLinux)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                NewStrings.of(context).t('linuxAppsHint'),
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: l10n.searchApps,
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: list.length,
              itemBuilder: (context, i) {
                final a = list[i];
                return CheckboxListTile(
                  value: _selected.containsKey(a.id),
                  title: Text(a.name, overflow: TextOverflow.ellipsis),
                  subtitle: Text(a.id, overflow: TextOverflow.ellipsis),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      _selected[a.id] = a;
                    } else {
                      _selected.remove(a.id);
                    }
                  }),
                );
              },
            ),
          ),
        ],
      );
    }
    final items = _selected.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return PageBody(
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.windowsExeHint,
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
              const SizedBox(height: 12),
              if (items.isEmpty) Text(l10n.noAppsSelected),
              for (final a in items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.apps_rounded),
                  title: Text(a.name),
                  subtitle: Text(a.id, overflow: TextOverflow.ellipsis),
                  trailing: IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() => _selected.remove(a.id)),
                  ),
                ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _addExe,
                icon: const Icon(Icons.add_rounded),
                label: Text(l10n.addProgram),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sitesTab(NewStrings ns, Color muted, ThemeData theme) {
    return PageBody(
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ns.t('sitesHint'),
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _siteCtl,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) {
                        // Do not keep "invalid site" on screen while the
                        // user is correcting it.
                        if (_siteError) setState(() => _siteError = false);
                      },
                      onSubmitted: (_) => _addSite(),
                      decoration: InputDecoration(
                        hintText: 'youtube.com',
                        errorText: _siteError ? ns.t('siteInvalid') : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _addSite,
                    child: Text(ns.t('addSite')),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_sites.isEmpty) Text(ns.t('noSites')),
              for (final s in _sites)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.public_off_rounded),
                  title: Text(s),
                  trailing: IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() => _sites.remove(s)),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          Platform.isLinux ? ns.t('linuxSitesNote') : ns.t('sitesNote'),
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ns = NewStrings.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.editApps),
          actions: [
            IconButton(
              tooltip: l10n.actionSave,
              icon: const Icon(Icons.check_rounded),
              onPressed: _save,
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: ns.t('tabApps')),
              Tab(text: ns.t('tabSites')),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _appsTab(l10n, muted, theme),
            _sitesTab(ns, muted, theme),
          ],
        ),
      ),
    );
  }
}
