import 'package:flutter/services.dart';

import '../domain/block_windows.dart';
import '../domain/focus_models.dart';
import 'blocking_service.dart';

/// Talks to the Kotlin FocusVpnService created by tools/patch_android_focus.py.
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
  Future<bool> apply(List<BlockedApp> apps, List<BlockWindow> windows) async {
    try {
      return await _channel.invokeMethod<bool>('apply', {
            'packages': apps.map((a) => a.id).toList(),
            'windows': [
              for (final w in windows) ...[w.startMs, w.endMs],
            ],
          }) ??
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
}
