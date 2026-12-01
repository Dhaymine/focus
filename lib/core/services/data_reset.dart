import 'dart:async';
import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../features/timetable/data/slot_presets.dart';
import '../../features/focus/data/blocking_provider.dart';
import '../../features/focus/data/focus_blocker.dart';
import '../../features/focus/data/focus_settings_controller.dart';
import '../../features/focus/data/strict.dart';
import '../../features/pomodoro/data/active_task_controller.dart';
import '../../features/pomodoro/data/appearance_controller.dart';
import '../../features/pomodoro/data/session_name_controller.dart';
import '../../features/pomodoro/data/timer_config_controller.dart';
import '../../features/pomodoro/data/timer_controller.dart';
import '../../features/sounds/data/ambient_controller.dart';
import '../../features/sounds/data/sound_settings_controller.dart';
import '../../features/sync/data/sync_controller.dart';
import '../database/database_provider.dart';
import 'app_settings.dart';
import 'preferences_provider.dart';

/// Erases everything stored on this device and returns the app to its
/// first-launch state. Data stored in a Supabase project is NOT touched.
Future<void> resetAllData(WidgetRef ref) async {
  final prefs = ref.read(sharedPreferencesProvider);
  final db = ref.read(appDatabaseProvider);

  // 1. Stop everything that is running.
  if (ref.read(strictLockedProvider)) {
    throw StateError('Strict mode is running');
  }
  ref.read(timerControllerProvider.notifier).stop(force: true);
  await ref.read(ambientProvider.notifier).stopAll();
  if (prefs.getBool('focus_block_applied') ?? false) {
    try {
      await ref.read(blockingServiceProvider).clear();
    } catch (_) {
      // Blocking could not be removed (for example the prompt was declined).
    }
  }
  try {
    await FlutterLocalNotificationsPlugin().cancelAll();
  } catch (_) {
    // Platform without scheduled notifications.
  }

  // Let a partial session finish writing before the tables are emptied.
  await Future<void>.delayed(const Duration(milliseconds: 500));

  // 2. Database (tasks include their timetable slots).
  await db.transaction(() async {
    await db.delete(db.subtasks).go();
    await db.delete(db.tasks).go();
    await db.delete(db.categories).go();
    await db.delete(db.countdowns).go();
    await db.delete(db.timerSessions).go();
  });

  // 3. Imported files.
  try {
    final dir = await getApplicationSupportDirectory();
    for (final name in const [
      'custom_sounds',
      'backgrounds',
      'countdown_backgrounds',
    ]) {
      final d = Directory(p.join(dir.path, name));
      if (await d.exists()) await d.delete(recursive: true);
    }
  } catch (_) {
    // Files that cannot be deleted are harmless leftovers.
  }

  // 4. Cloud connection and secure storage (cloud data itself is kept).
  try {
    await ref
        .read(syncControllerProvider.notifier)
        .clearConfig()
        .timeout(const Duration(seconds: 8), onTimeout: () {});
  } catch (_) {
    // Continue: local data must be erased even when offline.
  }

  // 5. Preferences, then rebuild every provider from the empty state.
  await prefs.clear();
  ref.invalidate(timerControllerProvider);
  ref.invalidate(timerConfigProvider);
  ref.invalidate(appearanceProvider);
  ref.invalidate(soundSettingsProvider);
  ref.invalidate(focusSettingsProvider);
  ref.invalidate(focusBlockerProvider);
  ref.invalidate(activeTaskIdProvider);
  ref.invalidate(activeSessionNameProvider);
  ref.invalidate(ambientProvider);
  ref.invalidate(slotPresetsProvider);
  ref.invalidate(localeProvider);
  ref.invalidate(themeModeProvider);
  ref.invalidate(syncControllerProvider);

  ref.read(timerControllerProvider);
  ref.read(focusBlockerProvider);
  ref.read(syncControllerProvider);
}
