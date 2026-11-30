import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/preferences_provider.dart';
import 'timer_config_controller.dart';

const _key = 'active_session_name';

/// Name of the study run in progress (the task title when started from a task,
/// or a name typed on the Focus screen). null = use the default.
class ActiveSessionNameController extends Notifier<String?> {
  @override
  String? build() => ref.read(sharedPreferencesProvider).getString(_key);

  Future<void> set(String? name) async {
    final v = name?.trim();
    final value = (v == null || v.isEmpty) ? null : v;
    state = value;
    final prefs = ref.read(sharedPreferencesProvider);
    if (value == null) {
      await prefs.remove(_key);
    } else {
      await prefs.setString(_key, value);
    }
  }
}

final activeSessionNameProvider =
    NotifierProvider<ActiveSessionNameController, String?>(
        ActiveSessionNameController.new);

/// The name to show for study sessions, or null for the localized "Study".
final studyNameProvider = Provider<String?>((ref) {
  final active = ref.watch(activeSessionNameProvider);
  if (active != null && active.trim().isNotEmpty) return active.trim();
  final d = ref.watch(timerConfigProvider).sessionName.trim();
  return d.isEmpty ? null : d;
});
