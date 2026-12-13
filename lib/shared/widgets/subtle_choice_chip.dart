import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Compact single-selection chip with a light selected state: a faint tint and
/// a colored outline, no check mark and no solid fill.
class SubtleChoiceChip extends StatelessWidget {
  const SubtleChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.leading,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  /// Optional small widget before the label (e.g. a color swatch).
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    return ChoiceChip(
      avatar: leading,
      label: Text(label, maxLines: 1, softWrap: false),
      selected: selected,
      showCheckmark: false,
      onSelected: (_) => onSelected(),
      backgroundColor: Colors.transparent,
      selectedColor: palette.selected.withValues(alpha: 0.14),
      side: BorderSide(color: selected ? palette.selected : palette.border),
      labelStyle: TextStyle(
        color: selected ? scheme.onSurface : palette.textSecondary,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}
