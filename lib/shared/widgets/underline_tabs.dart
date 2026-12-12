import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Simple text tabs with an underline under the selected one.
///
/// Each label stays on one line. When the tabs do not fit the width they
/// scroll horizontally (swipe, mouse drag or wheel) instead of being squeezed
/// or cut, in both left-to-right and right-to-left layouts, and the selected
/// tab is scrolled into view so its underline is always visible.
class UnderlineTabs<T> extends StatefulWidget {
  const UnderlineTabs({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
  });

  /// Value and label of each tab, in display order.
  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  State<UnderlineTabs<T>> createState() => _UnderlineTabsState<T>();
}

class _UnderlineTabsState<T> extends State<UnderlineTabs<T>> {
  final _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _revealSelected(animate: false);
  }

  @override
  void didUpdateWidget(UnderlineTabs<T> old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _revealSelected(animate: true);
  }

  void _revealSelected({required bool animate}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _selectedKey.currentContext;
      final box = ctx?.findRenderObject();
      if (!mounted || ctx == null || box == null) return;
      // Only this row's own scroll position moves; a page scrolling
      // vertically around it is left alone.
      Scrollable.of(ctx).position.ensureVisible(
        box,
        alignment: 0.5,
        duration: animate ? const Duration(milliseconds: 200) : Duration.zero,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.divider)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final item in widget.items)
              _Tab(
                key: item.$1 == widget.value ? _selectedKey : null,
                label: item.$2,
                selected: item.$1 == widget.value,
                onTap: () => widget.onChanged(item.$1),
              ),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? palette.selected : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected
                  ? theme.colorScheme.onSurface
                  : palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
