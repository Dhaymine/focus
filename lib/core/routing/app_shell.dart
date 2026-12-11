
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../localization/generated/app_localizations.dart';
import '../localization/ui_strings.dart';
import '../services/app_settings.dart';
import '../theme/app_colors.dart';
import '../utils/responsive.dart';
import 'shell_scope.dart';

class _Dest {
  const _Dest(this.icon, this.selectedIcon, this.label);
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// Index of the Timetable destination in the main navigation.
const int _timetableIndex = 3;

const double _barLabelPadding = 8;
const double _barLabelFontSize = 11;

/// True when every label fits on one line inside [slot].
bool _labelsFit(BuildContext context, List<String> labels, double slot) {
  if (slot <= 0) return false;
  final base =
      Theme.of(context).textTheme.labelMedium ?? const TextStyle(fontSize: 12);
  final style =
      base.copyWith(fontWeight: FontWeight.w600, fontSize: _barLabelFontSize);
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
  /// Width while the user is dragging the sidebar edge.
  /// The saved width is only written when the drag ends.
  double? _dragWidth;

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
      _Dest(Icons.check_circle_outline, Icons.check_circle_rounded,
          l10n.navTasks),
      _Dest(Icons.calendar_view_week_outlined,
          Icons.calendar_view_week_rounded, ui.t('ttBtn')),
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Responsive.fromWidth(constraints.maxWidth);

        if (size == ScreenSize.compact) {
          final slot =
              constraints.maxWidth / destinations.length - _barLabelPadding;
          final showLabels = _labelsFit(context, labels, slot);
          final current = _shell.currentIndex;

          return ShellScope(
            usesBottomNav: true,
            child: Scaffold(
              appBar: current == _timetableIndex
                  ? null
                  : AppBar(
                      title: Text(destinations[current].label),
                      actions: [settingsButton],
                    ),
              body: _shell,
              bottomNavigationBar: NavigationBarTheme(
                data: NavigationBarTheme.of(context).copyWith(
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

        final sidebar = ref.watch(sidebarProvider);
        final controller = ref.read(sidebarProvider.notifier);
        final hidden = sidebar.mode == SidebarMode.hidden;
        final stored = _dragWidth ?? sidebar.width;
        final width = SidebarState.effectiveWidth(
            sidebar.mode, stored, constraints.maxWidth);
        final showLabelsInSidebar =
            !hidden && width > SidebarState.compactWidth;
        final resizable = sidebar.mode == SidebarMode.expanded &&
            SidebarState.maxWidthFor(constraints.maxWidth) >=
                SidebarState.minWidth;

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
                        showLabels: showLabelsInSidebar,
                        resizable: resizable,
                        destinations: destinations,
                        selectedIndex: _shell.currentIndex,
                        onSelect: _onSelect,
                        mode: sidebar.mode,
                        onMode: controller.setMode,
                        onSettings: () => context.push('/settings'),
                        onDrag: (delta) {
                          final upper =
                              SidebarState.maxWidthFor(constraints.maxWidth);
                          setState(() {
                            _dragWidth = ((_dragWidth ?? width) + delta)
                                .clamp(SidebarState.minWidth, upper)
                                .toDouble();
                          });
                        },
                        onDragEnd: () {
                          final w = _dragWidth;
                          setState(() => _dragWidth = null);
                          if (w != null) controller.setWidth(w);
                        },
                        onResetWidth: () {
                          setState(() => _dragWidth = null);
                          controller.setWidth(SidebarState.defaultWidth);
                        },
                      ),
                    Expanded(child: _shell),
                  ],
                ),
                if (hidden)
                  PositionedDirectional(
                    top: 8,
                    start: 8,
                    child: IconButton.filledTonal(
                      icon: const Icon(Icons.menu_rounded),
                      tooltip: ui.t('sbShow'),
                      onPressed: controller.show,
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
    required this.resizable,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelect,
    required this.mode,
    required this.onMode,
    required this.onSettings,
    required this.onDrag,
    required this.onDragEnd,
    required this.onResetWidth,
  });

  final double width;
  final bool showLabels;
  final bool resizable;
  final List<_Dest> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final SidebarMode mode;
  final ValueChanged<SidebarMode> onMode;
  final VoidCallback onSettings;
  final ValueChanged<double> onDrag;
  final VoidCallback onDragEnd;
  final VoidCallback onResetWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final ui = UiStrings.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;

    final layoutMenu = PopupMenuButton<SidebarMode>(
      tooltip: ui.t('sbTitle'),
      icon: const Icon(Icons.view_sidebar_outlined),
      onSelected: onMode,
      itemBuilder: (_) => [
        CheckedPopupMenuItem(
          value: SidebarMode.expanded,
          checked: mode == SidebarMode.expanded,
          child: Text(ui.t('sbExpanded')),
        ),
        CheckedPopupMenuItem(
          value: SidebarMode.compact,
          checked: mode == SidebarMode.compact,
          child: Text(ui.t('sbCompact')),
        ),
        CheckedPopupMenuItem(
          value: SidebarMode.hidden,
          checked: mode == SidebarMode.hidden,
          child: Text(ui.t('sbHidden')),
        ),
      ],
    );

    final settingsItem = _SidebarItem(
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
      label: l10n.settings,
      selected: false,
      showLabel: showLabels,
      onTap: onSettings,
    );

    return SizedBox(
      width: width,
      child: Stack(
        children: [
          Container(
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
                    child: showLabels
                        ? Column(
                            children: [
                              settingsItem,
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: layoutMenu,
                              ),
                            ],
                          )
                        : Column(children: [settingsItem, layoutMenu]),
                  ),
                ],
              ),
            ),
          ),
          if (resizable)
            PositionedDirectional(
              top: 0,
              bottom: 0,
              end: 0,
              child: _ResizeHandle(
                tooltip: ui.t('sbResize'),
                rtl: rtl,
                onDrag: onDrag,
                onDragEnd: onDragEnd,
                onReset: onResetWidth,
              ),
            ),
        ],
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
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final bool selected;
  final bool showLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurface;
    final content = showLabel
        ? Row(
            children: [
              Icon(selected ? selectedIcon : icon, color: color),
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
        : Center(child: Icon(selected ? selectedIcon : icon, color: color));

    final item = Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected
            ? scheme.primary.withValues(alpha: 0.14)
            : Colors.transparent,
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

/// Draggable edge of the expanded sidebar.
class _ResizeHandle extends StatefulWidget {
  const _ResizeHandle({
    required this.tooltip,
    required this.rtl,
    required this.onDrag,
    required this.onDragEnd,
    required this.onReset,
  });

  final String tooltip;
  final bool rtl;
  final ValueChanged<double> onDrag;
  final VoidCallback onDragEnd;
  final VoidCallback onReset;

  @override
  State<_ResizeHandle> createState() => _ResizeHandleState();
}


class _ResizeHandleState extends State<_ResizeHandle> {
  bool _active = false;

  double? _pointerDownX;
  double? _lastGlobalX;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 600),
      child: MouseRegion(
        cursor: SystemMouseCursors.resizeColumn,
        onEnter: (_) => setState(() => _active = true),
        onExit: (_) => setState(() => _active = false),
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (event) {
            _pointerDownX = event.position.dx;
          },
          onPointerUp: (_) {
            _pointerDownX = null;
          },
          onPointerCancel: (_) {
            _pointerDownX = null;
          },
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,

            onHorizontalDragStart: (details) {
              // Start from the original pointer-down position,
              // so Flutter's gesture slop is included.
              _lastGlobalX =
                  _pointerDownX ?? details.globalPosition.dx;

              setState(() => _active = true);
            },

            onHorizontalDragUpdate: (details) {
              final currentX = details.globalPosition.dx;
              final previousX = _lastGlobalX;

              if (previousX != null) {
                final delta = currentX - previousX;
                widget.onDrag(widget.rtl ? -delta : delta);
              }

              _lastGlobalX = currentX;
            },

            onHorizontalDragEnd: (_) {
              _pointerDownX = null;
              _lastGlobalX = null;
              setState(() => _active = false);
              widget.onDragEnd();
            },

            onHorizontalDragCancel: () {
              _pointerDownX = null;
              _lastGlobalX = null;
              setState(() => _active = false);
              widget.onDragEnd();
            },

            onDoubleTap: widget.onReset,

            child: SizedBox(
              width: 10,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: _active ? 3 : 0,
                  color: primary.withValues(alpha: 0.6),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
