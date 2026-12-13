import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Connected single-choice control: a capsule with equal segments, a thin
/// outer border and a highlighted active segment that follows the global
/// palette. Same selected look as [SubtleChoiceChip] (faint tint + colored
/// outline), without check marks.
class SegmentedCapsule<T> extends StatelessWidget {
  const SegmentedCapsule({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
  });

  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    const height = 42.0;
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height / 2),
        border: Border.all(color: palette.border),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        children: [
          for (final (v, label) in items)
            Expanded(
              child: _Segment(
                key: ValueKey('segment-$label'),
                label: label,
                selected: v == value,
                onTap: () => onChanged(v),
                selectedColor: palette.selected,
                textColor: scheme.onSurface,
                mutedColor: palette.textSecondary,
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.selectedColor,
    required this.textColor,
    required this.mutedColor,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color selectedColor;
  final Color textColor;
  final Color mutedColor;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: radius,
              color: selected
                  ? selectedColor.withValues(alpha: 0.16)
                  : Colors.transparent,
              border: Border.all(
                color: selected ? selectedColor : Colors.transparent,
              ),
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: selected ? textColor : mutedColor,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
