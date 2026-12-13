import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../localization/generated/app_localizations.dart';
import '../localization/ui_strings.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../services/app_settings.dart';
import '../utils/responsive.dart';
import '../../features/updates/presentation/update_dot.dart';
import 'shell_scope.dart';

class _Dest {
  const _Dest(this.icon, this.selectedIcon, this.label);
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Index of the Timetable destination in the main navigation.
const int _timetableIndex = 3;

const double _barLabelPadding = 8; // horizontal breathing room per item
const double _barLabelFontSize = 11;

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
  final style = base.copyWith(
    fontWeight: FontWeight.w600,
    fontSize: _barLabelFontSize,
  );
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

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  /// Edge position while the user drags the sidebar edge, measured from the
  /// start side. Nothing is saved until the drag ends.
  double? _dragRaw;

  /// Width of the sidebar when the current drag began, so that a click or a
  /// jitter on the handle does not overwrite the saved width.
  double? _dragStartWidth;

  StatefulNavigationShell get _shell => widget.navigationShell;

  void _onSelect(int index) {
    _shell.goBranch(index, initialLocation: index == _shell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ui = UiStrings.of(context);

    final destinations = [
      _Dest(Icons.home_outlined, Icons.home_rounded, l10n.navHome),
      _Dest(Icons.timer_outlined, Icons.timer_rounded, l10n.navFocus),
      _Dest(
        Icons.check_circle_outline,
        Icons.check_circle_rounded,
        l10n.navTasks,
      ),
      _Dest(
        Icons.calendar_month_outlined,
        Icons.calendar_month_rounded,
        ui.t('ttBtn'),
      ),
      _Dest(Icons.event_outlined, Icons.event_rounded, l10n.navCountdown),
      _Dest(
        Icons.bar_chart_outlined,
        Icons.bar_chart_rounded,
        l10n.navStatistics,
      ),
    ];
    final labels = [for (final d in destinations) d.label];

    final settingsButton = IconButton(
      icon: const UpdateDotBadge(child: Icon(Icons.settings_outlined)),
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
          final current = _shell.currentIndex;
          return ShellScope(
            usesBottomNav: true,
            child: Scaffold(
              // The Timetable screen brings its own app bar (with its week
              // actions and a Settings button), so the shell adds none there.
              appBar: current == _timetableIndex
                  ? null
                  : AppBar(
                      title: Text(destinations[current].label),
                      actions: [settingsButton],
                    ),
              body: _shell,
              bottomNavigationBar: NavigationBarTheme(
                // Same size as the one used to decide whether labels fit.
                data: NavigationBarTheme.of(context).copyWith(
                  // Compact bar: a little lower still when it shows icons
                  // only (small phones, large text).
                  height: showLabels
                      ? AppTheme.navBarHeight
                      : AppTheme.navBarHeight - 8,
                  labelTextStyle: WidgetStateProperty.resolveWith(
                    (states) => TextStyle(
                      fontSize: _barLabelFontSize,
                      fontWeight: states.contains(WidgetState.selected)
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                ),
                child: NavigationBar(
                  selectedIndex: current,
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
                        tooltip: d.label,
                      ),
                  ],
                ),
              ),
            ),
          );
        }

        // Desktop / tablet: the sidebar follows the dragged edge.
        final saved = ref.watch(sidebarProvider);
        final controller = ref.read(sidebarProvider.notifier);
        final rtl = Directionality.of(context) == TextDirection.rtl;
        final dragging = _dragRaw != null;
        final raw = _dragRaw;

        // While dragging, the mode and width come from the pointer; otherwise
        // from the saved state.
        final mode = raw == null ? saved.mode : SidebarState.modeForRaw(raw);
        final stored = raw == null ? saved.width : SidebarState.clampWidth(raw);
        final width = SidebarState.effectiveWidth(
          mode,
          stored,
          constraints.maxWidth,
        );
        final hidden = mode == SidebarMode.hidden;
        final showLabels = width > SidebarState.compactWidth;

        return ShellScope(
          usesBottomNav: false,
          child: Scaffold(
            body: Stack(
              children: [
                Row(
                  children: [
                    if (!hidden)
                      _Sidebar(
                        width: width,
                        showLabels: showLabels,
                        destinations: destinations,
                        selectedIndex: _shell.currentIndex,
                        onSelect: _onSelect,
                        onHide: controller.hide,
                        onSettings: () => context.push('/settings'),
                      ),
                    Expanded(child: _shell),
                  ],
                ),
                if (hidden && !dragging)
                  PositionedDirectional(
                    top: 8,
                    start: 8,
                    child: IconButton.filledTonal(
                      icon: Icon(
                        rtl
                            ? Icons.keyboard_double_arrow_left_rounded
                            : Icons.keyboard_double_arrow_right_rounded,
                      ),
                      tooltip: ui.t('sbShow'),
                      visualDensity: VisualDensity.compact,
                      onPressed: controller.show,
                    ),
                  ),
                // The handle lives outside the sidebar so it keeps receiving
                // the drag even when the sidebar disappears mid-drag.
                if (!hidden || dragging)
                  PositionedDirectional(
                    start: width - _ResizeHandle.thickness / 2,
                    top: 0,
                    bottom: 0,
                    child: _ResizeHandle(
                      key: const ValueKey('sidebar-resize-handle'),
                      tooltip: ui.t('sbResize'),
                      rtl: rtl,
                      onDragStart: () => setState(() {
                        _dragRaw = width;
                        _dragStartWidth = width;
                      }),
                      onDrag: (delta) {
                        // Beyond this the sidebar cannot grow in this window,
                        // so extra movement is not stored up.
                        final upper = math.max(
                          SidebarState.compactWidth,
                          SidebarState.maxWidthFor(constraints.maxWidth),
                        );
                        setState(() {
                          _dragRaw = ((_dragRaw ?? width) + delta)
                              .clamp(0, upper)
                              .toDouble();
                        });
                      },
                      onDragEnd: () {
                        final r = _dragRaw;
                        final start = _dragStartWidth;
                        setState(() {
                          _dragRaw = null;
                          _dragStartWidth = null;
                        });
                        if (r == null) return;
                        final m = SidebarState.modeForRaw(r);
                        // A drag that did not really move keeps the saved
                        // width (the on-screen width can be smaller than it
                        // in a narrow window).
                        final moved = start == null || (r - start).abs() >= 2;
                        controller.commit(m, width: moved ? r : null);
                      },
                      onReset: controller.resetWidth,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.width,
    required this.showLabels,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelect,
    required this.onHide,
    required this.onSettings,
  });

  final double width;
  final bool showLabels;
  final List<_Dest> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onHide;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final ui = UiStrings.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    final hideIcon = Icon(
      rtl
          ? Icons.keyboard_double_arrow_right_rounded
          : Icons.keyboard_double_arrow_left_rounded,
    );
    final muted = theme.colorScheme.onSurfaceVariant;

    // Label while there is room, icon only (with a tooltip) otherwise.
    final hideButton = showLabels
        ? Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: onHide,
              icon: hideIcon,
              label: Text(
                ui.t('sbHide'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                softWrap: false,
              ),
              style: TextButton.styleFrom(
                foregroundColor: muted,
                visualDensity: VisualDensity.compact,
              ),
            ),
          )
        : Center(
            child: IconButton(
              onPressed: onHide,
              icon: hideIcon,
              tooltip: ui.t('sbHide'),
              color: muted,
              visualDensity: VisualDensity.compact,
            ),
          );

    return SizedBox(
      width: width,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: BorderDirectional(
            end: BorderSide(color: theme.dividerColor, width: 1),
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: hideButton,
              ),
              // Scrolls instead of overflowing in short windows.
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (var i = 0; i < destinations.length; i++)
                      _SidebarItem(
                        icon: destinations[i].icon,
                        selectedIcon: destinations[i].selectedIcon,
                        label: destinations[i].label,
                        selected: i == selectedIndex,
                        showLabel: showLabels,
                        onTap: () => onSelect(i),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: _SidebarItem(
                  icon: Icons.settings_outlined,
                  selectedIcon: Icons.settings_rounded,
                  label: l10n.settings,
                  selected: false,
                  showLabel: showLabels,
                  onTap: onSettings,
                  badge: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.showLabel,
    required this.onTap,
    this.badge = false,
  });

  final bool badge;
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final bool showLabel;
  final VoidCallback onTap;

  Widget _icon(IconData data, Color color) {
    final icon = Icon(data, color: color);
    return badge ? UpdateDotBadge(child: icon) : icon;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Same color roles the mobile NavigationBar uses (Material 3 defaults):
    // the selected indicator is secondaryContainer (the app's blue) and the
    // selected icon sits on it in onSecondaryContainer.
    final color = selected
        ? scheme.onSecondaryContainer
        : scheme.onSurfaceVariant;
    final content = showLabel
        ? Row(
            children: [
              _icon(selected ? selectedIcon : icon, color),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  softWrap: false,
                  style: TextStyle(
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          )
        : Center(child: _icon(selected ? selectedIcon : icon, color));

    final item = Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? scheme.secondaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: content,
            ),
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: showLabel ? item : Tooltip(message: label, child: item),
    );
  }
}

/// Draggable edge of the sidebar.
class _ResizeHandle extends StatefulWidget {
  const _ResizeHandle({
    super.key,
    required this.tooltip,
    required this.rtl,
    required this.onDragStart,
    required this.onDrag,
    required this.onDragEnd,
    required this.onReset,
  });

  static const double thickness = 10;

  final String tooltip;
  final bool rtl;
  final VoidCallback onDragStart;
  final ValueChanged<double> onDrag;
  final VoidCallback onDragEnd;
  final VoidCallback onReset;

  @override
  State<_ResizeHandle> createState() => _ResizeHandleState();
}

class _ResizeHandleState extends State<_ResizeHandle> {
  bool _active = false;

  @override
  Widget build(BuildContext context) {
    final accent = context.palette.selected;
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        onEnter: (_) => setState(() => _active = true),
        onExit: (_) => setState(() => _active = false),
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: (_) {
            setState(() => _active = true);
            widget.onDragStart();
          },
          onHorizontalDragUpdate: (d) =>
              widget.onDrag(widget.rtl ? -d.delta.dx : d.delta.dx),
          onHorizontalDragEnd: (_) {
            setState(() => _active = false);
            widget.onDragEnd();
          },
          onHorizontalDragCancel: () {
            setState(() => _active = false);
            widget.onDragEnd();
          },
          onDoubleTap: widget.onReset,
          child: SizedBox(
            width: _ResizeHandle.thickness,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: _active ? 3 : 0,
                color: accent,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
