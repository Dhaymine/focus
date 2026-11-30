import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../pomodoro/data/timer_controller.dart';
import '../../pomodoro/domain/timer_snapshot.dart';
import 'focus_settings_controller.dart';

/// True while strict mode is on and a study session is running.
final strictLockedProvider = Provider<bool>((ref) {
  final settings = ref.watch(focusSettingsProvider);
  if (!settings.strictMode) return false;
  final snap = ref.watch(timerControllerProvider);
  return snap.status == TimerStatus.running && snap.segment.isStudy;
});
