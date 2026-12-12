import 'package:flutter/material.dart';

import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/level_selector.dart';
import 'task_style.dart';

/// Low / Medium / High selection, shared by the task priority and the event
/// importance so both look and behave the same. Values are 0, 1 and 2.
class PrioritySelector extends StatelessWidget {
  const PrioritySelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return LevelSelector(
      value: value,
      onChanged: onChanged,
      options: [
        LevelOption(label: l10n.priorityLow, color: priorityColor(0)),
        LevelOption(label: l10n.priorityMedium, color: priorityColor(1)),
        LevelOption(label: l10n.priorityHigh, color: priorityColor(2)),
      ],
    );
  }
}
