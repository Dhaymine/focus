import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/palette_presets.dart';

/// Six compact previews of the global color palettes. Every preview is fully
/// tappable and shows both colors of the palette and its name.
class PaletteSelector extends StatelessWidget {
  const PaletteSelector({
    super.key,
    required this.value,
    required this.onChanged,
    this.presets = PalettePresets.all,
  });

  final PalettePreset value;
  final ValueChanged<PalettePreset> onChanged;
  final List<PalettePreset> presets;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        // 3 columns on wide areas, 2 on phones.
        final cols = c.maxWidth >= 420 ? 3 : 2;
        const gap = 10.0;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final p in presets)
              SizedBox(
                width: w,
                child: PalettePreview(
                  preset: p,
                  selected: p.id == value.id,
                  onTap: () => onChanged(p),
                ),
              ),
          ],
        );
      },
    );
  }
}

class PalettePreview extends StatelessWidget {
  const PalettePreview({
    super.key,
    required this.preset,
    required this.selected,
    required this.onTap,
  });

  final PalettePreset preset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(14);
    return Semantics(
      button: true,
      selected: selected,
      label: preset.name,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('palette-${preset.id}'),
          borderRadius: radius,
          onTap: onTap,
          child: Ink(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: radius,
              color: selected
                  ? palette.selected.withValues(alpha: 0.10)
                  : Colors.transparent,
              border: Border.all(
                color: selected ? palette.selected : palette.border,
                width: selected ? 2 : 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 28,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Row(
                      // Tight height: a child-less ColoredBox would otherwise
                      // collapse to zero height and show no color at all.
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: ColoredBox(color: preset.primary)),
                        Expanded(child: ColoredBox(color: preset.secondary)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (selected) ...[
                      Icon(
                        Icons.check_circle_rounded,
                        size: 14,
                        color: palette.selectedText,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        preset.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
