import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Label + minus/plus buttons. Tap the value to type an exact number.
class NumberStepper extends StatelessWidget {
  const NumberStepper({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.step = 1,
    this.description,
    this.valueText,
  });

  final String label;
  final String? description;
  final int value;
  final int min;
  final int max;
  final int step;
  final String? valueText;
  final ValueChanged<int> onChanged;

  Future<void> _edit(BuildContext context) async {
    final controller = TextEditingController(text: '$value');
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onSubmitted: (v) => Navigator.pop(ctx, int.tryParse(v)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(controller.text)),
            child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
          ),
        ],
      ),
    );
    if (result != null) onChanged(result.clamp(min, max));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface.withValues(alpha: 0.6);
    final labelStyle = theme.textTheme.bodyLarge;
    final valueStyle = theme.textTheme.titleMedium?.copyWith(
      fontWeight: FontWeight.w700,
    );
    final shownValue = valueText ?? '$value';

    final minus = IconButton(
      icon: const Icon(Icons.remove_circle_outline),
      onPressed: value > min
          ? () => onChanged((value - step).clamp(min, max))
          : null,
    );
    final plus = IconButton(
      icon: const Icon(Icons.add_circle_outline),
      onPressed: value < max
          ? () => onChanged((value + step).clamp(min, max))
          : null,
    );
    final valueButton = InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _edit(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text(shownValue, style: valueStyle),
      ),
    );
    final labelColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: labelStyle),
        if (description != null)
          Text(
            description!,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scaler = MediaQuery.textScalerOf(context);
          final direction = Directionality.of(context);
          double measure(String text, TextStyle? style) {
            final painter = TextPainter(
              text: TextSpan(text: text, style: style),
              textDirection: direction,
              textScaler: scaler,
              maxLines: 1,
            )..layout();
            final w = painter.width;
            painter.dispose();
            return w;
          }

          // Two 48 dp buttons plus the value and its padding.
          final controlsWidth = 96 + measure(shownValue, valueStyle) + 16;
          final sideBySide =
              measure(label, labelStyle) + 12 + controlsWidth <=
              constraints.maxWidth;
          if (sideBySide) {
            return Row(
              children: [
                Expanded(child: labelColumn),
                minus,
                valueButton,
                plus,
              ],
            );
          }
          // Not enough room: the label keeps the full width on its own line
          // instead of being squeezed into a narrow column of letters.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              labelColumn,
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [minus, valueButton, plus],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
