import 'dart:convert';

import 'package:flutter/services.dart';

import '../domain/block_windows.dart';
import '../domain/focus_models.dart';
import 'blocking_service.dart';

/// Talks to the Kotlin services created by tools/patch_android_focus.py.
class AndroidVpnBlockingService implements BlockingService {
  static const _channel = MethodChannel('focus/blocking');

  @override
  bool get supported => true;
  @override
  bool get handlesSchedule => true;

  @override
  Future<bool> hasPermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<List<BlockedApp>> installedApps() async {
    final raw = await _channel
            .invokeListMethod<Map<Object?, Object?>>('installedApps') ??
        const [];
    return [
      for (final m in raw) BlockedApp(id: '${m['package']}', name: '${m['name']}'),
    ];
  }

  @override
  Future<bool> apply(List<BlockSegment> segments, String lockMessage) async {
    try {
      final plan = jsonEncode([for (final s in segments) s.toJson()]);
      return await _channel
              .invokeMethod<bool>('apply', {'plan': plan, 'msg': lockMessage}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> clear() async {
    try {
      return await _channel.invokeMethod<bool>('stop') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> lockAvailable() async {
    try {
      return await _channel.invokeMethod<bool>('lockReady') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> openLockSettings() async {
    try {
      await _channel.invokeMethod<bool>('openLockSettings');
    } catch (_) {
      // Settings screen could not be opened.
    }
  }

  /// The lock runs inside the native accessibility service.
  @override
  Future<void> setAppLock(List<String> ids) async {}
}
