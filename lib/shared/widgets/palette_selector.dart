import 'package:flutter/material.dart';

import '../../core/localization/ui_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/palette_presets.dart';

/// Compact previews of the global color palettes (two swatches + name each).
/// The first [PalettePresets.initialCount] are shown; "See all" reveals the
/// rest. Every preview is fully tappable.
class PaletteSelector extends StatefulWidget {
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
  State<PaletteSelector> createState() => _PaletteSelectorState();
}

class _PaletteSelectorState extends State<PaletteSelector> {
  late bool _all =
      widget.presets.indexWhere((p) => p.id == widget.value.id) >=
      PalettePresets.initialCount;

  @override
  Widget build(BuildContext context) {
    final ui = UiStrings.of(context);
    final hasMore = widget.presets.length > PalettePresets.initialCount;
    final shown = _all || !hasMore
        ? widget.presets
        : widget.presets.take(PalettePresets.initialCount).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, c) {
            // 3 columns on wide areas, 2 on phones.
            final cols = c.maxWidth >= 420 ? 3 : 2;
            const gap = 10.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final p in shown)
                  SizedBox(
                    width: w,
                    child: PalettePreview(
                      preset: p,
                      selected: p.id == widget.value.id,
                      onTap: () => widget.onChanged(p),
                    ),
                  ),
              ],
            );
          },
        ),
        if (hasMore) ...[
          const SizedBox(height: 8),
          Center(
            child: TextButton.icon(
              key: const ValueKey('palette-see-all'),
              onPressed: () => setState(() => _all = !_all),
              icon: Icon(
                _all
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
              ),
              label: Text(ui.t(_all ? 'seeLess' : 'seeAll')),
            ),
          ),
        ],
      ],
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
