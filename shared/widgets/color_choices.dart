import 'package:flutter/material.dart';

import 'color_picker_dialog.dart';

/// A round color swatch with a selection ring.
class ColorSwatchDot extends StatelessWidget {
  const ColorSwatchDot({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
    this.size = 34,
    this.unselectedBorder,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final double size;

  /// Ring shown while not selected. Transparent when null.
  final Color? unselectedBorder;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected
                ? scheme.onSurface
                : (unselectedBorder ?? Colors.transparent),
            width: selected || unselectedBorder == null ? 3 : 1,
          ),
        ),
      ),
    );
  }
}

/// The rainbow "+" button that opens the full color picker.
class ColorSpectrumButton extends StatelessWidget {
  const ColorSpectrumButton({super.key, required this.onTap, this.size = 34});

  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: SweepGradient(colors: [
            Color(0xFFFF0000),
            Color(0xFFFFFF00),
            Color(0xFF00FF00),
            Color(0xFF00FFFF),
            Color(0xFF0000FF),
            Color(0xFFFF00FF),
            Color(0xFFFF0000),
          ]),
        ),
        child: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
      ),
    );
  }
}

/// Preset swatches plus the full-spectrum picker. The single color chooser
/// used by the timetable, the Focus accent color and the countdown events.
class ColorChoices extends StatelessWidget {
  const ColorChoices({
    super.key,
    required this.palette,
    required this.value,
    required this.onChanged,
    this.leading = const [],
    this.size = 34,
    this.spacing = 10,
    this.unselectedBorder,
    this.defaultPickerColor,
  });

  final List<Color> palette;

  /// Selected ARGB value, or null when nothing (e.g. "Auto") is selected.
  final int? value;
  final ValueChanged<int> onChanged;

  /// Widgets shown before the swatches (e.g. an "Auto" chip).
  final List<Widget> leading;
  final double size;
  final double spacing;
  final Color? unselectedBorder;

  /// Color the picker opens on when [value] is null. Defaults to the theme's
  /// primary color.
  final Color? defaultPickerColor;

  Future<void> _pick(BuildContext context) async {
    final initial = value != null
        ? Color(value!)
        : (defaultPickerColor ?? Theme.of(context).colorScheme.primary);
    final c = await showColorPickerDialog(context, initial);
    if (c != null) onChanged(c.toARGB32());
  }

  @override
  Widget build(BuildContext context) {
    final inPalette = value != null && palette.any((c) => c.toARGB32() == value);
    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        ...leading,
        for (final c in palette)
          ColorSwatchDot(
            color: c,
            selected: value == c.toARGB32(),
            size: size,
            unselectedBorder: unselectedBorder,
            onTap: () => onChanged(c.toARGB32()),
          ),
        // A custom color stays visible (and re-editable) once chosen.
        if (value != null && !inPalette)
          ColorSwatchDot(
            color: Color(value!),
            selected: true,
            size: size,
            unselectedBorder: unselectedBorder,
            onTap: () => _pick(context),
          ),
        ColorSpectrumButton(size: size, onTap: () => _pick(context)),
      ],
    );
  }
}
