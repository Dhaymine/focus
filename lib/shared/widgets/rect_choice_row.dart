import 'package:flutter/material.dart';

import 'subtle_choice_chip.dart';

/// Single-choice row of rectangular chips, identical to the Pending /
/// Completed selector of Tasks (it is built from the same [SubtleChoiceChip]).
class RectChoiceRow<T> extends StatelessWidget {
  const RectChoiceRow({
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
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (v, label) in items)
          SubtleChoiceChip(
            key: ValueKey('choice-$label'),
            label: label,
            selected: v == value,
            onSelected: () => onChanged(v),
          ),
      ],
    );
  }
}
