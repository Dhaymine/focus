import 'dart:math' as math;

import 'package:flutter/widgets.dart';

enum ScreenSize { compact, medium, expanded }

class Responsive {
  Responsive._();

  static const double mediumBreakpoint = 600;
  static const double expandedBreakpoint = 1000;

  static ScreenSize of(BuildContext context) =>
      fromWidth(MediaQuery.sizeOf(context).width);

  /// Same breakpoints, driven by an explicit width (e.g. from a
  /// [LayoutBuilder]) instead of the whole window.
  static ScreenSize fromWidth(double width) {
    if (width >= expandedBreakpoint) return ScreenSize.expanded;
    if (width >= mediumBreakpoint) return ScreenSize.medium;
    return ScreenSize.compact;
  }
}

/// Desktop-only layout helpers. Everything here returns the original values
/// for phone-sized windows, so mobile layouts are unaffected.
class DesktopLayout {
  DesktopLayout._();

  /// Windows at least this wide (maximized / full screen) get wide layouts.
  static const double wideWindow = 1280;

  /// Content width from which cards, icons and text start to grow.
  static const double scaleStart = 1100;

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= wideWindow;

  /// Maximum width of a page's content: [base] normally, [wide] when the
  /// window is large, so content no longer sits in a narrow centered column.
  static double maxContentWidth(
    BuildContext context,
    double base, {
    double wide = 1900,
  }) => isWide(context) ? math.max(base, wide) : base;

  /// Growth factor (1.0 up to [scaleStart], then gently up to 1.3) for icons,
  /// cards and spacing, derived from the width the content really gets.
  static double scaleFor(double contentWidth) => contentWidth <= scaleStart
      ? 1.0
      : (contentWidth / scaleStart).clamp(1.0, 1.3).toDouble();
}

/// The current [DesktopLayout.scaleFor] value, provided by `PageBody`.
class ContentScale extends InheritedWidget {
  const ContentScale({super.key, required this.scale, required super.child});

  final double scale;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ContentScale>()?.scale ?? 1.0;

  @override
  bool updateShouldNotify(ContentScale old) => old.scale != scale;
}
