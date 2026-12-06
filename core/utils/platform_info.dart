import 'dart:io';

/// One place for "which kind of platform is this" questions, so that features
/// shared by the desktop platforms (Windows and Linux) do not repeat
/// `Platform.isWindows || Platform.isLinux` everywhere.
class PlatformInfo {
  PlatformInfo._();

  static bool get isMobile => Platform.isAndroid || Platform.isIOS;

  /// Windows or Linux: a resizable top-level window managed by
  /// `window_manager`.
  static bool get isDesktop => Platform.isWindows || Platform.isLinux;
}
