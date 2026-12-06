import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import '../utils/platform_info.dart';

/// Windows and Linux: shrinks the window into a small always-on-top timer.
class MiniWindowController extends Notifier<bool> {
  Size? _previous;

  @override
  bool build() => false;

  Future<void> setMini(bool value) async {
    if (!PlatformInfo.isDesktop || value == state) return;
    try {
      if (value) {
        _previous = await windowManager.getSize();
        await windowManager.setMinimumSize(const Size(260, 180));
        await windowManager.setSize(const Size(340, 230));
        await windowManager.setAlwaysOnTop(true);
      } else {
        await windowManager.setAlwaysOnTop(false);
        await windowManager.setMinimumSize(const Size(400, 400));
        await windowManager.setSize(_previous ?? const Size(1100, 760));
      }
      state = value;
    } catch (_) {
      // Window could not be resized; stay in the current mode.
    }
  }
}

final miniWindowProvider =
    NotifierProvider<MiniWindowController, bool>(MiniWindowController.new);
