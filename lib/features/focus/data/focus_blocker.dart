import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/new_strings.dart';
import '../../../core/services/app_settings.dart';
import '../../../core/services/preferences_provider.dart';
import '../../../core/utils/platform_info.dart';
import '../../pomodoro/data/timer_controller.dart';
import '../domain/block_windows.dart';
import '../domain/focus_models.dart';
import 'blocking_provider.dart';
import 'blocking_service.dart';
import 'focus_settings_controller.dart';

const _appliedFlag = 'focus_block_applied';
const _systemSettings = 'com.android.settings';

class BlockStatus {
  const BlockStatus({
    this.active = false,
    this.problem,
    this.manualUntilMs,
    this.lockReady = true,
  });

  /// Something is being blocked right now.
  final bool active;
  final BlockProblem? problem;
  final int? manualUntilMs;

  /// App lock can work (Android: accessibility service is on).
  final bool lockReady;
}

/// Decides when blocking must be on and drives the platform backend.
/// Sources: manual timed block, the running Pomodoro timer (always when strict
/// mode is on) and strict mode's lock of the system Settings.
class FocusBlocker extends Notifier<BlockStatus> {
  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  bool _busy = false;
  bool _dirty = false;
  bool _disposed = false;
  bool _lockReady = true;
  bool _vpnDenied = false;
  String? _appliedSig;
  String? _failedSig;
  BlockProblem? _lastProblem;
  int _manualStart = 0;
  int _manualUntil = 0;

  @override
  BlockStatus build() {
    ref.listen(focusSettingsProvider, (_, __) => _request());
    ref.listen(
      timerControllerProvider.select(
        (s) => (s.status, s.segmentIndex, s.segmentEndsAtMs, s.awaitingNext),
      ),
      (_, __) => _request(),
    );
    _lifecycle = AppLifecycleListener(onResume: () {
      // The Android service may have been killed while in the background.
      if (Platform.isAndroid) _appliedSig = null;
      _request();
    });
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
      _lifecycle?.dispose();
    });
    Future.microtask(_request);
    return const BlockStatus();
  }

  // ----------------------------------------------------------------- public

  void startManual(int minutes) {
    final now = DateTime.now().millisecondsSinceEpoch;
    _manualStart = now;
    _manualUntil = now + minutes * 60000;
    _failedSig = null;
    _request();
  }

  /// Strict mode keeps a manual block running until it ends.
  void stopManual() {
    if (ref.read(focusSettingsProvider).strictMode) return;
    _manualUntil = 0;
    _request();
  }

  void retry() {
    _failedSig = null;
    _appliedSig = null;
    _request();
  }

  Future<void> openLockSettings() =>
      ref.read(blockingServiceProvider).openLockSettings();

  // ---------------------------------------------------------------- internal

  void _request() {
    if (_disposed) return;
    if (_busy) {
      _dirty = true;
      return;
    }
    unawaited(_run());
  }

  Future<void> _run() async {
    _busy = true;
    try {
      do {
        _dirty = false;
        await _reconcile();
      } while (_dirty && !_disposed);
    } finally {
      _busy = false;
    }
  }

  void _emit(bool active, BlockProblem? problem) {
    if (_disposed) return;
    _lastProblem = problem;
    final now = DateTime.now().millisecondsSinceEpoch;
    state = BlockStatus(
      active: active,
      problem: problem,
      manualUntilMs: _manualUntil > now ? _manualUntil : null,
      lockReady: _lockReady,
    );
  }

  /// Wakes up at the next boundary. No timer is created when nothing is planned.
  void _scheduleNext(List<BlockSegment> segments, int now) {
    _timer?.cancel();
    _timer = null;
    int? next;
    for (final s in segments) {
      for (final t in [s.startMs, s.endMs]) {
        if (t > now && (next == null || t < next)) next = t;
      }
    }
    if (next != null) {
      _timer = Timer(Duration(milliseconds: next - now + 300), _request);
    }
  }

  /// Removes blocking if it was applied. Returns false if removal failed.
  Future<bool> _release(BlockingService service) async {
    _appliedSig = null;
    _failedSig = null;
    _vpnDenied = false;
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getBool(_appliedFlag) ?? false) {
      final ok = await service.clear();
      if (ok) await prefs.setBool(_appliedFlag, false);
      return ok;
    }
    return true;
  }

  String _lockMessage() {
    final code = ref.read(localeProvider)?.languageCode ??
        PlatformDispatcher.instance.locale.languageCode;
    return NewStrings.forCode(code).t('lockToast');
  }

  Future<void> _reconcile() async {
    if (_disposed) return;
    final service = ref.read(blockingServiceProvider);
    if (!service.supported) return;

    final prefs = ref.read(sharedPreferencesProvider);
    final settings = ref.read(focusSettingsProvider);
    final snap = ref.read(timerControllerProvider);
    final now = DateTime.now().millisecondsSinceEpoch;
    _lockReady = await service.lockAvailable();

    final profile = settings.activeProfile;
    final apps = [for (final a in profile?.apps ?? const <BlockedApp>[]) a.id];
    final sites = List<String>.of(profile?.sites ?? const <String>[]);
    final strict = settings.strictMode;
    final auto = settings.autoWithPomodoro || strict;

    final raw = <SourceWindow>[];
    final manualActive = _manualUntil > now;
    if (manualActive) {
      raw.add(SourceWindow(
          _manualStart, _manualUntil, apps, sites, const <String>[]));
    }
    final pomo = auto
        ? pomodoroWindows(
            snap,
            includeBreaks: settings.blockBreaks || PlatformInfo.isDesktop,
          )
        : const <BlockWindow>[];
    for (final w in pomo) {
      if (w.endMs > now) {
        raw.add(SourceWindow(w.startMs, w.endMs, apps, sites, const <String>[]));
      }
    }
    if (strict && settings.strictLockSettings && Platform.isAndroid) {
      for (final w in pomodoroWindows(snap, includeBreaks: false)) {
        if (w.endMs > now) {
          raw.add(SourceWindow(
            w.startMs,
            w.endMs,
            const <String>[],
            const <String>[],
            const [_systemSettings],
          ));
        }
      }
    }

    final segments = buildSegments(raw, lock: settings.lockApps);
    _scheduleNext(segments, now);

    BlockSegment? cur;
    for (final s in segments) {
      if (s.contains(now)) cur = s;
    }
    final wantedButEmpty =
        (manualActive || pomo.isNotEmpty) && apps.isEmpty && sites.isEmpty;

    final shouldApply =
        service.handlesSchedule ? segments.isNotEmpty : cur != null;
    if (!shouldApply) {
      await service.setAppLock(const []);
      final ok = await _release(service);
      _emit(
        false,
        ok
            ? (wantedButEmpty ? BlockProblem.noApps : null)
            : BlockProblem.applyFailed,
      );
      return;
    }

    final lockMsg = _lockMessage();
    final String sig;
    if (service.handlesSchedule) {
      sig = jsonEncode([for (final s in segments) s.toJson()]) + lockMsg;
    } else {
      sig = '${cur!.apps.join('|')}#${cur.sites.join('|')}';
    }

    if (sig == _failedSig) {
      _emit(false, _lastProblem);
      return;
    }
    if (sig != _appliedSig) {
      var vpnOk = true;
      final needsVpn =
          segments.any((s) => s.apps.isNotEmpty || s.sites.isNotEmpty);
      if (needsVpn && !await service.hasPermission()) {
        vpnOk = await service.requestPermission();
      }
      final ok = await service.apply(segments, lockMsg);
      if (!ok) {
        _failedSig = sig;
        _emit(false, BlockProblem.applyFailed);
        return;
      }
      _appliedSig = sig;
      _vpnDenied = !vpnOk;
      await prefs.setBool(_appliedFlag, true);
    }
    if (!service.handlesSchedule) {
      await service.setAppLock(
        // Linux has no per-program network rule: closing the program is
        // its only app blocking, so it is always on there.
        (settings.lockApps || Platform.isLinux) && cur != null
            ? cur.apps
            : const <String>[],
      );
    }
    _emit(
      cur != null,
      _vpnDenied
          ? BlockProblem.vpnPermission
          : (wantedButEmpty ? BlockProblem.noApps : null),
    );
  }
}

final focusBlockerProvider =
    NotifierProvider<FocusBlocker, BlockStatus>(FocusBlocker.new);
