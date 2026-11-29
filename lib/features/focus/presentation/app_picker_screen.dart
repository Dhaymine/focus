import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;

import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_body.dart';
import '../data/blocking_provider.dart';
import '../data/focus_settings_controller.dart';
import '../domain/focus_models.dart';

/// Android: pick installed apps. Windows: pick .exe programs.
class AppPickerScreen extends ConsumerStatefulWidget {
  const AppPickerScreen({super.key, required this.profileId});

  final String profileId;

  @override
  ConsumerState<AppPickerScreen> createState() => _AppPickerScreenState();
}

class _AppPickerScreenState extends ConsumerState<AppPickerScreen> {
  final Map<String, BlockedApp> _selected = {};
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
      }
    }
    if (Platform.isAndroid) _loadApps();
  }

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

  Future<void> _save() async {
    await ref
        .read(focusSettingsProvider.notifier)
        .setApps(widget.profileId, _selected.values.toList());
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);

    final Widget body;
    if (Platform.isAndroid) {
      if (_loading) {
        body = const Center(child: CircularProgressIndicator());
      } else if (_failed || _installed == null) {
        body = Center(child: Text(l10n.appsLoadFailed));
      } else {
        final q = _query.toLowerCase();
        final list = _installed!
            .where((a) =>
                q.isEmpty ||
                a.name.toLowerCase().contains(q) ||
                a.id.toLowerCase().contains(q))
            .toList();
        body = Column(
          children: [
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
    } else {
      final items = _selected.values.toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      body = PageBody(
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
                      onPressed: () =>
                          setState(() => _selected.remove(a.id)),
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

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.editApps),
        actions: [
          IconButton(
            tooltip: l10n.actionSave,
            icon: const Icon(Icons.check_rounded),
            onPressed: _save,
          ),
        ],
      ),
      body: body,
    );
  }
}
