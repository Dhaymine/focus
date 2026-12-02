import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../localization/generated/app_localizations.dart';
import '../theme/app_colors.dart';
import '../utils/responsive.dart';

class _Dest {
  const _Dest(this.icon, this.selectedIcon, this.label);
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Approximate fixed sizes of the Material navigation rail, used only to
/// decide when the rail must drop its labels or scroll.
const double _railChromeHeight = 140; // logo (76) + settings button (64)
const double _railItemWithLabel = 84;
const double _railItemIconOnly = 68;
const double _railLabelSlot = 72; // rail is 80 wide; keep a small margin
const double _barLabelPadding = 16; // horizontal breathing room per item

/// True when every label fits on one line inside [slot] logical pixels.
///
/// The labels are measured with the real text style, language and text scale,
/// so this adapts to French/Arabic labels and to large system fonts instead of
/// relying on a fixed screen width.
bool _labelsFit(BuildContext context, List<String> labels, double slot) {
  if (slot <= 0) return false;
  final base =
      Theme.of(context).textTheme.labelMedium ?? const TextStyle(fontSize: 12);
  // The selected destination is the widest state, so measure that one.
  final style = base.copyWith(fontWeight: FontWeight.w600);
  final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
  final direction = Directionality.of(context);
  for (final label in labels) {
    final painter = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    if (width > slot) return false;
  }
  return true;
}

class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onSelect(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final destinations = [
      _Dest(Icons.home_outlined, Icons.home_rounded, l10n.navHome),
      _Dest(Icons.timer_outlined, Icons.timer_rounded, l10n.navFocus),
      _Dest(Icons.check_circle_outline, Icons.check_circle_rounded,
          l10n.navTasks),
      _Dest(Icons.event_outlined, Icons.event_rounded, l10n.navCountdown),
      _Dest(Icons.bar_chart_outlined, Icons.bar_chart_rounded,
          l10n.navStatistics),
    ];
    final labels = [for (final d in destinations) d.label];

    final settingsButton = IconButton(
      icon: const Icon(Icons.settings_outlined),
      tooltip: l10n.settings,
      onPressed: () => context.push('/settings'),
    );

    // Everything below is driven by the space this shell actually gets, so it
    // reacts live when the window is resized or the device is rotated.
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Responsive.fromWidth(constraints.maxWidth);

        if (size == ScreenSize.compact) {
          // Labels stay only while every one of them fits under its icon.
          final slot =
              constraints.maxWidth / destinations.length - _barLabelPadding;
          final showLabels = _labelsFit(context, labels, slot);
          return Scaffold(
            appBar: AppBar(
              title: Text(destinations[navigationShell.currentIndex].label),
              actions: [settingsButton],
            ),
            body: navigationShell,
            bottomNavigationBar: NavigationBar(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: _onSelect,
              labelBehavior: showLabels
                  ? NavigationDestinationLabelBehavior.alwaysShow
                  : NavigationDestinationLabelBehavior.alwaysHide,
              destinations: [
                for (final d in destinations)
                  NavigationDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: d.label,
                  ),
              ],
            ),
          );
        }

        final extended = size == ScreenSize.expanded;
        final count = destinations.length;
        final withLabelsHeight = _railChromeHeight + count * _railItemWithLabel;
        final iconOnlyHeight = _railChromeHeight + count * _railItemIconOnly;

        // Labels under the icons need room both across and down the rail.
        final labelsBelow = !extended &&
            _labelsFit(context, labels, _railLabelSlot) &&
            constraints.maxHeight >= withLabelsHeight;

        // If even the compact rail is taller than the window, let it scroll
        // instead of overflowing.
        final neededHeight = labelsBelow ? withLabelsHeight : iconOnlyHeight;
        final railHeight = math.max(constraints.maxHeight, neededHeight);

        return Scaffold(
          body: Row(
            children: [
              SingleChildScrollView(
                child: SizedBox(
                  height: railHeight,
                  child: NavigationRail(
                    selectedIndex: navigationShell.currentIndex,
                    onDestinationSelected: _onSelect,
                    extended: extended,
                    labelType: labelsBelow
                        ? NavigationRailLabelType.all
                        : NavigationRailLabelType.none,
                    leading: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: AppColors.accentGradient,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child:
                            const Icon(Icons.bolt_rounded, color: Colors.white),
                      ),
                    ),
                    trailing: Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: settingsButton,
                    ),
                    destinations: [
                      for (final d in destinations)
                        NavigationRailDestination(
                          icon: Icon(d.icon),
                          selectedIcon: Icon(d.selectedIcon),
                          label: Text(d.label),
                        ),
                    ],
                  ),
                ),
              ),
              const VerticalDivider(width: 1),
              Expanded(child: navigationShell),
            ],
          ),
        );
      },
    );
  }
}
