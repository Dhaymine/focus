import 'package:flutter/material.dart';

import '../../tasks/presentation/task_style.dart';

/// Luminance above which dark text is used. 0.30 is where white text drops to
/// a 3:1 contrast ratio, the WCAG minimum for bold text: white stays on the
/// saturated colors the app already uses (red, blue) and switches to dark on
/// light ones (yellow, amber, pastels), which is what Excel users pick.
const double _darkTextAbove = 0.30;

/// The text color that reads best on a slot painted with [background]:
/// white on dark and saturated colors, near-black on light ones.
Color onSlotColor(Color background) =>
    background.computeLuminance() > _darkTextAbove
        ? const Color(0xFF1B1B1F)
        : Colors.white;

/// The color a slot imported with [argb] is drawn in: its own color, or, when
/// the Excel cell had none, the app's automatic color for a new task.
/// Imported tasks are created with the default priority (1), so that is the
/// color the timetable shows for them.
Color importedSlotColor(int? argb) =>
    argb != null ? Color(argb) : priorityColor(1);
