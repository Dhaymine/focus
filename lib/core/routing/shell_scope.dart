import 'package:flutter/widgets.dart';

/// Tells screens shown inside the app shell which navigation layout is active.
///
/// Screens outside the shell (or tests that pump a screen alone) get `false`.
class ShellScope extends InheritedWidget {
  const ShellScope({
    super.key,
    required this.usesBottomNav,
    required super.child,
  });

  /// True on the narrow mobile layout (bottom navigation bar).
  final bool usesBottomNav;

  static bool usesBottomNavOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellScope>()?.usesBottomNav ??
      false;

  @override
  bool updateShouldNotify(ShellScope oldWidget) =>
      usesBottomNav != oldWidget.usesBottomNav;
}
