import 'dart:async';
import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

class ScheduledAlert {
  const ScheduledAlert({
    required this.atMs,
    required this.title,
    required this.body,
  });

  final int atMs;
  final String title;
  final String body;
}

final notificationServiceProvider =
    Provider<NotificationService>((ref) => NotificationService());

/// Schedules system notifications for timer boundaries and task reminders.
/// Supported on Android and iOS. On Linux the plugin cannot schedule, so the
/// alerts are kept in memory and shown by a 1-second check while FOCUS runs
/// (the window may be closed to the background, not quit). On Windows it is a
/// no-op (the plugin does not support scheduled notifications there).
class NotificationService {
  late final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const int _baseId = 1000;
  static const int _slots = 16;
  static const int _taskBaseId = 100000;
  static const int _taskIdRange = 900000;

  bool get supported =>
      Platform.isAndroid || Platform.isIOS || Platform.isLinux;

  // Linux only: alerts waiting for their time, by notification id.
  final Map<int, _PendingLinux> _linuxPending = {};
  Timer? _linuxTicker;

  Future<void> _init() async {
    if (_initialized) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      linux: LinuxInitializationSettings(defaultActionName: 'Open FOCUS'),
    );
    await _plugin.initialize(settings);
    _initialized = true;
  }

  Future<void> requestPermissions({required bool askExact}) async {
    if (!supported) return;
    try {
      await _init();
      if (Platform.isAndroid) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await android?.requestNotificationsPermission();
        if (askExact) {
          final can = await android?.canScheduleExactNotifications() ?? true;
          if (!can) await android?.requestExactAlarmsPermission();
        }
      } else if (Platform.isIOS) {
        await _plugin
            .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, badge: false, sound: true);
      }
    } catch (_) {
      // Permission flow failed; alerts simply will not show.
    }
  }

  Future<AndroidScheduleMode> _scheduleMode() async {
    var mode = AndroidScheduleMode.inexactAllowWhileIdle;
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final can = await android?.canScheduleExactNotifications() ?? false;
      if (can) mode = AndroidScheduleMode.exactAllowWhileIdle;
    }
    return mode;
  }

  // ---------------------------------------------------------- timer alerts

  Future<void> _cancelPending() async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final p in pending) {
      if (p.id >= _baseId && p.id < _baseId + _slots) {
        await _plugin.cancel(p.id);
      }
    }
  }

  /// Replaces all pending timer notifications with [alerts].
  Future<void> schedule(List<ScheduledAlert> alerts,
      {required bool vibrate}) async {
    if (!supported) return;
    try {
      await _init();
      if (Platform.isLinux) {
        _linuxSchedule(alerts);
        return;
      }
      await _cancelPending();
      if (alerts.isEmpty) return;

      final mode = await _scheduleMode();

      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          vibrate ? 'focus_alerts_vibrate' : 'focus_alerts_silent',
          'Timer alerts',
          channelDescription: 'Alerts when a timer session ends',
          importance: Importance.max,
          priority: Priority.high,
          enableVibration: vibrate,
          category: AndroidNotificationCategory.alarm,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBadge: false,
        ),
      );

      final now = DateTime.now().millisecondsSinceEpoch;
      var i = 0;
      for (final a in alerts) {
        if (a.atMs <= now + 500 || i >= _slots) continue;
        await _plugin.zonedSchedule(
          _baseId + i,
          a.title,
          a.body,
          tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, a.atMs),
          details,
          androidScheduleMode: mode,
        );
        i++;
      }
    } catch (_) {
      // Scheduling failed; in-app alerts still work.
    }
  }

  // ------------------------------------------------------- Linux scheduler

  /// Replaces the pending timer alerts (ids in the timer range only; task
  /// reminders are kept).
  void _linuxSchedule(List<ScheduledAlert> alerts) {
    _linuxPending
        .removeWhere((id, _) => id >= _baseId && id < _baseId + _slots);
    final now = DateTime.now().millisecondsSinceEpoch;
    var i = 0;
    for (final a in alerts) {
      if (a.atMs <= now + 500 || i >= _slots) continue;
      _linuxPending[_baseId + i] =
          _PendingLinux(a.atMs, a.title, a.body);
      i++;
    }
    _linuxStartTicker();
  }

  void _linuxStartTicker() {
    if (_linuxPending.isEmpty) {
      _linuxTicker?.cancel();
      _linuxTicker = null;
      return;
    }
    // A wall-clock check (not one long Timer) so alerts are still on time
    // after the computer was suspended.
    _linuxTicker ??=
        Timer.periodic(const Duration(seconds: 1), (_) => _linuxTick());
  }

  void _linuxTick() {
    final now = DateTime.now().millisecondsSinceEpoch;
    final due = [
      for (final e in _linuxPending.entries)
        if (e.value.atMs <= now) e.key,
    ];
    for (final id in due) {
      final a = _linuxPending.remove(id);
      if (a == null) continue;
      unawaited(_linuxShow(id, a));
    }
    if (_linuxPending.isEmpty) {
      _linuxTicker?.cancel();
      _linuxTicker = null;
    }
  }

  Future<void> _linuxShow(int id, _PendingLinux a) async {
    try {
      await _plugin.show(
        id,
        a.title,
        a.body,
        const NotificationDetails(linux: LinuxNotificationDetails()),
      );
    } catch (_) {
      // No notification service on this desktop; in-app alerts still work.
    }
  }

  // --------------------------------------------------------- task reminders

  /// Stable notification id derived from the task id (FNV-1a).
  int taskNotificationId(String taskId) {
    var h = 0x811c9dc5;
    for (final c in taskId.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return _taskBaseId + (h % _taskIdRange);
  }

  Future<void> scheduleTaskReminder({
    required String taskId,
    required String title,
    required String body,
    required DateTime at,
  }) async {
    if (!supported) return;
    try {
      await _init();
      final id = taskNotificationId(taskId);
      if (Platform.isLinux) {
        _linuxPending.remove(id);
        if (at.isAfter(DateTime.now())) {
          _linuxPending[id] =
              _PendingLinux(at.millisecondsSinceEpoch, title, body);
          _linuxStartTicker();
        }
        return;
      }
      await _plugin.cancel(id);
      if (!at.isAfter(DateTime.now())) return;

      final mode = await _scheduleMode();
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'focus_task_reminders',
          'Task reminders',
          channelDescription: 'Reminders for your tasks',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          presentBadge: false,
        ),
      );
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        tz.TZDateTime.fromMillisecondsSinceEpoch(
            tz.UTC, at.millisecondsSinceEpoch),
        details,
        androidScheduleMode: mode,
      );
    } catch (_) {
      // Reminder could not be scheduled.
    }
  }

  Future<void> cancelTaskReminder(String taskId) async {
    if (!supported) return;
    try {
      await _init();
      if (Platform.isLinux) {
        _linuxPending.remove(taskNotificationId(taskId));
        return;
      }
      await _plugin.cancel(taskNotificationId(taskId));
    } catch (_) {
      // Nothing to cancel.
    }
  }
}

class _PendingLinux {
  const _PendingLinux(this.atMs, this.title, this.body);

  final int atMs;
  final String title;
  final String body;
}
