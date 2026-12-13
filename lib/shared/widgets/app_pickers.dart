import 'package:flutter/material.dart';

import '../../core/localization/regional.dart';
import '../../core/theme/app_colors.dart';

/// Date picker used everywhere in the app. For Arabic (Morocco) it shows an
/// own calendar (Monday first, Moroccan month names, Western digits); other
/// languages use the standard Material picker unchanged.
Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
}) {
  if (!isMoroccanArabic(Localizations.localeOf(context))) {
    return showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
  }
  return showDialog<DateTime>(
    context: context,
    builder: (_) => MoroccanDatePickerDialog(
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    ),
  );
}

/// 24-hour time picker with Western digits for Arabic (Morocco); the standard
/// Material picker otherwise.
Future<TimeOfDay?> showAppTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
}) {
  if (!isMoroccanArabic(Localizations.localeOf(context))) {
    return showTimePicker(context: context, initialTime: initialTime);
  }
  return showDialog<TimeOfDay>(
    context: context,
    builder: (_) => MoroccanTimePickerDialog(initialTime: initialTime),
  );
}

const _weekdayShort = ['إثن', 'ثلا', 'أرب', 'خمي', 'جمع', 'سبت', 'أحد'];

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

class MoroccanDatePickerDialog extends StatefulWidget {
  const MoroccanDatePickerDialog({
    super.key,
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
  });

  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;

  @override
  State<MoroccanDatePickerDialog> createState() =>
      _MoroccanDatePickerDialogState();
}

class _MoroccanDatePickerDialogState extends State<MoroccanDatePickerDialog> {
  late DateTime _selected = _dateOnly(widget.initialDate);
  late DateTime _month = DateTime(_selected.year, _selected.month);

  bool _enabled(DateTime d) =>
      !d.isBefore(_dateOnly(widget.firstDate)) &&
      !d.isAfter(_dateOnly(widget.lastDate));

  bool get _canPrev => DateTime(
    _month.year,
    _month.month,
  ).isAfter(DateTime(widget.firstDate.year, widget.firstDate.month));
  bool get _canNext => DateTime(
    _month.year,
    _month.month,
  ).isBefore(DateTime(widget.lastDate.year, widget.lastDate.month));

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final m = MaterialLocalizations.of(context);
    // Monday = column 0.
    final offset = (DateTime(_month.year, _month.month, 1).weekday - 1) % 7;
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final cells = offset + daysInMonth;
    final rows = (cells / 7).ceil();
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  IconButton(
                    key: const ValueKey('picker-prev-month'),
                    onPressed: _canPrev
                        ? () => setState(
                            () => _month = DateTime(
                              _month.year,
                              _month.month - 1,
                            ),
                          )
                        : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                  Expanded(
                    child: Text(
                      '${moroccanMonths[_month.month - 1]} ${_month.year}',
                      key: const ValueKey('picker-month-title'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('picker-next-month'),
                    onPressed: _canNext
                        ? () => setState(
                            () => _month = DateTime(
                              _month.year,
                              _month.month + 1,
                            ),
                          )
                        : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final w in _weekdayShort)
                    Expanded(
                      child: Center(
                        child: Text(
                          w,
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              for (var r = 0; r < rows; r++)
                Row(
                  children: [
                    for (var c = 0; c < 7; c++)
                      Expanded(
                        child: _cell(r * 7 + c - offset + 1, daysInMonth),
                      ),
                  ],
                ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(m.cancelButtonLabel),
                  ),
                  TextButton(
                    key: const ValueKey('picker-ok'),
                    onPressed: () => Navigator.of(context).pop(_selected),
                    child: Text(m.okButtonLabel),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(int day, int daysInMonth) {
    if (day < 1 || day > daysInMonth) return const SizedBox(height: 40);
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    final date = DateTime(_month.year, _month.month, day);
    final enabled = _enabled(date);
    final selected = date == _selected;
    final today = date == _dateOnly(DateTime.now());
    return SizedBox(
      height: 40,
      child: Center(
        child: InkResponse(
          key: ValueKey('picker-day-$day'),
          onTap: enabled ? () => setState(() => _selected = date) : null,
          child: Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? palette.selected : null,
              border: today && !selected
                  ? Border.all(color: palette.selected)
                  : null,
            ),
            child: Text(
              '$day',
              style: TextStyle(
                color: !enabled
                    ? palette.textSecondary.withValues(alpha: 0.4)
                    : (selected ? palette.onSelected : scheme.onSurface),
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MoroccanTimePickerDialog extends StatefulWidget {
  const MoroccanTimePickerDialog({super.key, required this.initialTime});

  final TimeOfDay initialTime;

  @override
  State<MoroccanTimePickerDialog> createState() =>
      _MoroccanTimePickerDialogState();
}

class _MoroccanTimePickerDialogState extends State<MoroccanTimePickerDialog> {
  late int _hour = widget.initialTime.hour;
  late int _minute = widget.initialTime.minute;

  @override
  Widget build(BuildContext context) {
    final m = MaterialLocalizations.of(context);
    String two(int v) => v.toString().padLeft(2, '0');
    Widget column(
      String keyName,
      int value,
      int max,
      ValueChanged<int> onChanged,
    ) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: ValueKey('time-$keyName-up'),
            icon: const Icon(Icons.keyboard_arrow_up_rounded),
            onPressed: () => onChanged((value + 1) % max),
          ),
          Text(
            two(value),
            key: ValueKey('time-$keyName'),
            style: Theme.of(context).textTheme.displaySmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          IconButton(
            key: ValueKey('time-$keyName-down'),
            icon: const Icon(Icons.keyboard_arrow_down_rounded),
            onPressed: () => onChanged((value - 1 + max) % max),
          ),
        ],
      );
    }

    return AlertDialog(
      content: Directionality(
        // Hours on the left of the minutes, as everywhere for clock times.
        textDirection: TextDirection.ltr,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            column('hour', _hour, 24, (v) => setState(() => _hour = v)),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text(':', style: TextStyle(fontSize: 32)),
            ),
            column('minute', _minute, 60, (v) => setState(() => _minute = v)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(m.cancelButtonLabel),
        ),
        TextButton(
          key: const ValueKey('picker-ok'),
          onPressed: () =>
              Navigator.of(context)
                  .pop(TimeOfDay(hour: _hour, minute: _minute)),
          child: Text(m.okButtonLabel),
        ),
      ],
    );
  }
}
