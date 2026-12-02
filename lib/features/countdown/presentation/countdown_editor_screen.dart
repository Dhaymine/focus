import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show debugPrint, debugPrintStack;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/validation/required_text.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/page_body.dart';
import '../../tasks/presentation/task_style.dart';
import '../data/countdown_providers.dart';
import '../domain/countdown_draft.dart';

class CountdownEditorScreen extends ConsumerStatefulWidget {
  const CountdownEditorScreen({super.key, this.countdownId});

  /// null = create a new event.
  final String? countdownId;

  @override
  ConsumerState<CountdownEditorScreen> createState() =>
      _CountdownEditorScreenState();
}

class _CountdownEditorScreenState extends ConsumerState<CountdownEditorScreen> {
  final _title = TextEditingController();
  final _titleFocus = FocusNode();
  final _scroll = ScrollController();
  late DateTime _target;
  int _importance = 1;
  bool _favorite = false;
  bool _notify = true;
  int _color = categoryColors.first.toARGB32();
  String? _photo;
  bool _loading = false;

  /// Guards against double taps creating the same event twice.
  bool _saving = false;

  /// True once Save was pressed with a blank title. The error text is always
  /// derived from the *current* title, so it can never be stale.
  bool _showTitleError = false;

  bool get _editing => widget.countdownId != null;

  String? _titleErrorText(AppLocalizations l10n) =>
      _showTitleError && !hasText(_title.text) ? l10n.titleRequired : null;

  void _onTitleChanged(String _) {
    if (_showTitleError) setState(() {});
  }

  void _revealTitleError() {
    setState(() => _showTitleError = true);
    if (_scroll.hasClients && _scroll.offset > 0) _scroll.jumpTo(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _titleFocus.requestFocus();
    });
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _target = DateTime(now.year, now.month, now.day + 1, 9);
    if (_editing) {
      _loading = true;
      _load();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _titleFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final row =
        await ref.read(countdownRepositoryProvider).getById(widget.countdownId!);
    if (!mounted) return;
    setState(() {
      if (row != null) {
        _title.text = row.title;
        _target = row.targetAt;
        _importance = row.importance;
        _favorite = row.isFavorite;
        _notify = row.notifyEnabled;
        _color = row.colorValue;
        _photo = row.backgroundPath;
      }
      _loading = false;
    });
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _target,
      firstDate: DateTime(DateTime.now().year - 1),
      lastDate: DateTime(DateTime.now().year + 15),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_target),
    );
    if (time == null) return;
    setState(() {
      _target =
          DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _pickPhoto() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
      );
      if (res == null || res.files.isEmpty) return;
      final source = res.files.first.path;
      if (source == null) throw Exception('no path');
      final dir = await getApplicationSupportDirectory();
      final target = Directory(p.join(dir.path, 'countdown_backgrounds'));
      await target.create(recursive: true);
      final dest = p.join(target.path,
          '${DateTime.now().millisecondsSinceEpoch}${p.extension(source)}');
      await File(source).copy(dest);
      if (mounted) setState(() => _photo = dest);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.importFailed)));
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!hasText(_title.text)) {
      _revealTitleError();
      return;
    }
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final draft = CountdownDraft(
      id: widget.countdownId,
      title: _title.text.trim(),
      targetAt: _target,
      colorValue: _color,
      importance: _importance,
      isFavorite: _favorite,
      notifyEnabled: _notify,
      backgroundPath: _photo,
    );

    setState(() => _saving = true);
    try {
      await ref.read(countdownRepositoryProvider).save(draft);
    } catch (error, stack) {
      // A storage failure is reported as such, never as a missing title.
      debugPrint('FOCUS_COUNTDOWN_SAVE_ERROR: $error');
      debugPrintStack(stackTrace: stack);
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text(l10n.saveFailed)));
      return;
    }
    if (!mounted) return;
    messenger.hideCurrentSnackBar();
    context.pop();
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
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
      await ref.read(countdownRepositoryProvider).delete(widget.countdownId!);
      if (mounted) context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.editEvent)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    Widget heading(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            text,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? l10n.editEvent : l10n.newEvent),
        actions: [
          if (_editing)
            IconButton(
              tooltip: l10n.actionDelete,
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: _delete,
            ),
          IconButton(
            tooltip: l10n.actionSave,
            icon: const Icon(Icons.check_rounded),
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
      body: PageBody(
        controller: _scroll,
        children: [
          AppCard(
            child: Column(
              children: [
                TextField(
                  controller: _title,
                  focusNode: _titleFocus,
                  textInputAction: TextInputAction.done,
                  onChanged: _onTitleChanged,
                  decoration: InputDecoration(
                    labelText: l10n.eventTitleLabel,
                    errorText: _titleErrorText(l10n),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.eventDateLabel),
                  subtitle: Text(formatDateTime(context, _target)),
                  trailing: const Icon(Icons.edit_calendar_rounded),
                  onTap: _pickDateTime,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(l10n.importanceLabel),
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment(value: 0, label: Text(l10n.priorityLow)),
                    ButtonSegment(value: 1, label: Text(l10n.priorityMedium)),
                    ButtonSegment(value: 2, label: Text(l10n.priorityHigh)),
                  ],
                  selected: {_importance},
                  onSelectionChanged: (s) =>
                      setState(() => _importance = s.first),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.favoriteLabel),
                  value: _favorite,
                  onChanged: (v) => setState(() => _favorite = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.notifyAtEvent),
                  value: _notify,
                  onChanged: (v) => setState(() => _notify = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                heading(l10n.colorLabel),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final c in categoryColors)
                      GestureDetector(
                        onTap: () => setState(() => _color = c.toARGB32()),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _color == c.toARGB32()
                                  ? theme.colorScheme.onSurface
                                  : Colors.transparent,
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                heading(l10n.backgroundLabel),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pickPhoto,
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(l10n.choosePhoto),
                    ),
                    if (_photo != null)
                      TextButton.icon(
                        onPressed: () => setState(() => _photo = null),
                        icon: const Icon(Icons.close_rounded),
                        label: Text(l10n.removePhoto),
                      ),
                  ],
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
