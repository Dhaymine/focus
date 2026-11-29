import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/preferences_provider.dart';
import '../../pomodoro/data/timer_controller.dart';
import '../domain/block_windows.dart';
import '../domain/focus_models.dart';
import 'blocking_provider.dart';
import 'blocking_service.dart';
import 'focus_settings_controller.dart';

const _appliedFlag = 'focus_block_applied';

class BlockStatus {
  const BlockStatus({this.active = false, this.problem, this.manualUntilMs});

  /// Apps are being blocked right now.
  final bool active;
  final BlockProblem? problem;
  final int? manualUntilMs;
}

/// Decides when blocking must be on and drives the platform backend.
/// Sources: manual timed block and the running Pomodoro timer.
class FocusBlocker extends Notifier<BlockStatus> {
  Timer? _timer;
  AppLifecycleListener? _lifecycle;
  bool _busy = false;
  bool _dirty = false;
  bool _disposed = false;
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

  void stopManual() {
    _manualUntil = 0;
    _request();
  }

  void retry() {
    _failedSig = null;
    _request();
  }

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
    );
  }

  void _scheduleNext(List<BlockWindow> windows, int now) {
    _timer?.cancel();
    int? next;
    for (final w in windows) {
      for (final t in [w.startMs, w.endMs]) {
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
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs.getBool(_appliedFlag) ?? false) {
      final ok = await service.clear();
      if (ok) await prefs.setBool(_appliedFlag, false);
      return ok;
    }
    return true;
  }

  Future<void> _reconcile() async {
    if (_disposed) return;
    final service = ref.read(blockingServiceProvider);
    if (!service.supported) return;

    final prefs = ref.read(sharedPreferencesProvider);
    final settings = ref.read(focusSettingsProvider);
    final snap = ref.read(timerControllerProvider);
    final now = DateTime.now().millisecondsSinceEpoch;

    final raw = <BlockWindow>[];
    if (_manualUntil > now) raw.add(BlockWindow(_manualStart, _manualUntil));
    if (settings.autoWithPomodoro) {
      raw.addAll(pomodoroWindows(
        snap,
        includeBreaks: settings.blockBreaks || Platform.isWindows,
      ));
    }
    final windows = mergeWindows(raw).where((w) => w.endMs > now).toList();
    _scheduleNext(windows, now);

    final activeNow = windows.any((w) => w.contains(now));
    final shouldApply = service.handlesSchedule ? windows.isNotEmpty : activeNow;
    final apps = settings.activeProfile?.apps ?? const <BlockedApp>[];

    if (!shouldApply) {
      final ok = await _release(service);
      _emit(false, ok ? null : BlockProblem.applyFailed);
      return;
    }
    if (apps.isEmpty) {
      await _release(service);
      _emit(false, BlockProblem.noApps);
      return;
    }

    final appsSig = apps.map((a) => a.id).join('|');
    final sig = service.handlesSchedule
        ? '$appsSig#${windows.map((w) => '${w.startMs}-${w.endMs}').join(',')}'
        : appsSig;

    if (sig == _failedSig) {
      _emit(false, _lastProblem);
      return;
    }
    if (sig != _appliedSig) {
      if (!await service.hasPermission()) {
        if (!await service.requestPermission()) {
          _failedSig = sig;
          _emit(false, BlockProblem.vpnPermission);
          return;
        }
      }
      final ok = await service.apply(apps, windows);
      if (!ok) {
        _failedSig = sig;
        _emit(false, BlockProblem.applyFailed);
        return;
      }
      _appliedSig = sig;
      await prefs.setBool(_appliedFlag, true);
    }
    _emit(activeNow, null);
  }
}

final focusBlockerProvider =
    NotifierProvider<FocusBlocker, BlockStatus>(FocusBlocker.new);
