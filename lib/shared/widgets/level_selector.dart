import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class LevelOption {
  const LevelOption({required this.label, required this.color});

  final String label;

  /// Subtle accent of this level (a dot, and the tint when selected).
  final Color color;
}

/// Compact single-selection control for a few ordered levels (priority,
/// importance). The option at index `i` has the value `i`.
///
/// Options share the row equally when every label fits on one line;
/// otherwise they wrap onto the next row at their natural width. A label is
/// never broken across lines.
class LevelSelector extends StatelessWidget {
  const LevelSelector({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  final List<LevelOption> options;
  final int value;
  final ValueChanged<int> onChanged;

  static const double _spacing = 8;
  // Horizontal padding (2 x 14), the dot (8) and the gap after it (8).
  static const double _chrome = 44;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelLarge
            ?.copyWith(fontWeight: FontWeight.w700) ??
        const TextStyle(fontWeight: FontWeight.w700);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);

    double widest = 0;
    for (final o in options) {
      final painter = TextPainter(
        text: TextSpan(text: o.label, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final needed = (widest + _chrome) * options.length +
            _spacing * (options.length - 1);
        final sharesRow = needed <= constraints.maxWidth;

        Widget pill(int i) => _LevelPill(
              option: options[i],
              selected: i == value,
              style: style,
              onTap: () => onChanged(i),
            );

        if (sharesRow) {
          return Row(
            children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0) const SizedBox(width: _spacing),
                Expanded(child: pill(i)),
              ],
            ],
          );
        }
        return Wrap(
          spacing: _spacing,
          runSpacing: _spacing,
          children: [for (var i = 0; i < options.length; i++) pill(i)],
        );
      },
    );
  }
}

class _LevelPill extends StatelessWidget {
  const _LevelPill({
    required this.option,
    required this.selected,
    required this.style,
    required this.onTap,
  });

  final LevelOption option;
  final bool selected;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(
        color: selected ? option.color : palette.border,
        width: selected ? 1.5 : 1,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? option.color.withValues(alpha: 0.16) : Colors.transparent,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: option.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      option.label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: style.copyWith(
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: selected
                            ? scheme.onSurface
                            : palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
