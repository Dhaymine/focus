import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/localization/generated/app_localizations.dart';

/// "45 min" below one hour, "1h 30m" from one hour up.
String formatDuration(AppLocalizations l10n, int minutes) {
  if (minutes < 60) return l10n.minutesShort(minutes);
  return l10n.durationHm(minutes ~/ 60, minutes % 60);
}

/// Label + minus/plus buttons. Tap the value to type hours and minutes.
class DurationField extends StatelessWidget {
  const DurationField({
    super.key,
    required this.label,
    required this.minutes,
    required this.minMinutes,
    required this.maxMinutes,
    required this.onChanged,
    this.step = 5,
  });

  final String label;
  final int minutes;
  final int minMinutes;
  final int maxMinutes;
  final int step;
  final ValueChanged<int> onChanged;

  Future<void> _edit(BuildContext context) async {
    final result = await showDialog<int>(
      context: context,
      builder: (_) => _DurationDialog(label: label, minutes: minutes),
    );
    if (result != null) onChanged(result.clamp(minMinutes, maxMinutes));
  }

  /// Room taken by the two step buttons (48 each), the value and its padding.
  static const double _buttonsWidth = 48 * 2;
  static const double _valuePadding = 16;
  static const double _gap = 12;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.bodyLarge;
    final valueStyle =
        theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);
    final valueText = formatDuration(l10n, minutes);

    final minus = IconButton(
      icon: const Icon(Icons.remove_circle_outline),
      onPressed: minutes > minMinutes
          ? () => onChanged((minutes - step).clamp(minMinutes, maxMinutes))
          : null,
    );
    final plus = IconButton(
      icon: const Icon(Icons.add_circle_outline),
      onPressed: minutes < maxMinutes
          ? () => onChanged((minutes + step).clamp(minMinutes, maxMinutes))
          : null,
    );
    final value = InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _edit(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text(valueText, style: valueStyle),
      ),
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

          final labelWidth = measure(label, labelStyle);
          final controlsWidth =
              _buttonsWidth + measure(valueText, valueStyle) + _valuePadding;
          // Side by side only while the whole label fits on one line next to
          // the controls; otherwise the label gets the full width.
          final sideBySide =
              labelWidth + _gap + controlsWidth <= constraints.maxWidth;

          if (sideBySide) {
            return Row(
              children: [
                Expanded(child: Text(label, style: labelStyle)),
                minus,
                value,
                plus,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: labelStyle),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                // Shrinks the controls slightly instead of overflowing when
                // even they do not fit (tiny widths, very large text).
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [minus, value, plus],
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

class _DurationDialog extends StatefulWidget {
  const _DurationDialog({required this.label, required this.minutes});

  final String label;
  final int minutes;

  @override
  State<_DurationDialog> createState() => _DurationDialogState();
}

class _DurationDialogState extends State<_DurationDialog> {
  late final TextEditingController _hours;
  late final TextEditingController _mins;

  @override
  void initState() {
    super.initState();
    _hours = TextEditingController(text: '${widget.minutes ~/ 60}');
    _mins = TextEditingController(text: '${widget.minutes % 60}');
  }

  @override
  void dispose() {
    _hours.dispose();
    _mins.dispose();
    super.dispose();
  }

  int _value() =>
      (int.tryParse(_hours.text) ?? 0) * 60 + (int.tryParse(_mins.text) ?? 0);

  Widget _field(TextEditingController c, String label, {bool focus = false}) {
    return Expanded(
      child: TextField(
        controller: c,
        autofocus: focus,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(3),
        ],
        decoration: InputDecoration(labelText: label),
        onSubmitted: (_) => Navigator.pop(context, _value()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.label),
      content: Row(
        children: [
          _field(_hours, l10n.unitHours, focus: true),
          const SizedBox(width: 12),
          _field(_mins, l10n.unitMinutes),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _value()),
          child: Text(MaterialLocalizations.of(context).okButtonLabel),
        ),
      ],
    );
  }
}
