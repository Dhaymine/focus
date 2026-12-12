import 'package:flutter/material.dart';

import '../../core/localization/generated/app_localizations.dart';
import '../../core/localization/ui_strings.dart';
import '../../core/theme/app_colors.dart';

/// Appearance choice: System, Light or Dark, each with an icon, a name and a
/// short description.
///
/// The three options sit side by side when the available width allows it and
/// are stacked otherwise, so it adapts to the space it gets rather than to
/// the platform.
class ThemeModeSelector extends StatelessWidget {
  const ThemeModeSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;

  /// Narrowest width that still fits three tiles in a row.
  static const double sideBySideMinWidth = 540;

  /// Descriptions may use at most this many lines, otherwise they are hidden.
  static const int maxDescriptionLines = 2;

  // Tile geometry, used to know how much width a description really gets:
  // padding (2 x 14), icon circle (40) + gap (12), and room kept for the
  // check mark of the selected tile (8 + 20) so every tile measures the same.
  static const double _tileSpacing = 12;
  static const double _tileChrome = 28 + 52 + 28;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final ui = UiStrings.of(context);

    final options = [
      (
        ThemeMode.system,
        Icons.desktop_windows_outlined,
        l10n.themeSystem,
        ui.t('thSystemDesc'),
      ),
      (
        ThemeMode.light,
        Icons.light_mode_outlined,
        l10n.themeLight,
        ui.t('thLightDesc'),
      ),
      (
        ThemeMode.dark,
        Icons.dark_mode_outlined,
        l10n.themeDark,
        ui.t('thDarkDesc'),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final sideBySide = constraints.maxWidth >= sideBySideMinWidth;
        final tileWidth = sideBySide
            ? (constraints.maxWidth - 2 * _tileSpacing) / 3
            : constraints.maxWidth;
        final showDescriptions = _descriptionsFit(
          context,
          [for (final o in options) o.$4],
          tileWidth - _tileChrome,
        );

        final tiles = [
          for (final o in options)
            _ThemeOptionTile(
              icon: o.$2,
              title: o.$3,
              description: showDescriptions ? o.$4 : null,
              selected: value == o.$1,
              onTap: () => onChanged(o.$1),
            ),
        ];

        if (sideBySide) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < tiles.length; i++) ...[
                  if (i > 0) const SizedBox(width: _tileSpacing),
                  Expanded(child: tiles[i]),
                ],
              ],
            ),
          );
        }
        return Column(
          children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              tiles[i],
            ],
          ],
        );
      },
    );
  }
}

/// True when every description fits in [ThemeModeSelector.maxDescriptionLines]
/// lines at [width]. All three are shown or all three are hidden, so the
/// options always look alike. Names and icons are never affected.
bool _descriptionsFit(BuildContext context, List<String> texts, double width) {
  if (width <= 0) return false;
  final style = Theme.of(context).textTheme.bodySmall;
  final scaler = MediaQuery.textScalerOf(context);
  final direction = Directionality.of(context);
  for (final text in texts) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
    )..layout(maxWidth: width);
    final lines = painter.computeLineMetrics().length;
    painter.dispose();
    if (lines > ThemeModeSelector.maxDescriptionLines) return false;
  }
  return true;
}

class _ThemeOptionTile extends StatelessWidget {
  const _ThemeOptionTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  /// Null when there is not enough room for the description.
  final String? description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;
    final accent = palette.selected;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(
        color: selected ? accent : palette.border,
        width: selected ? 2 : 1,
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        color: selected ? accent.withValues(alpha: 0.12) : Colors.transparent,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: selected
                        ? accent.withValues(alpha: 0.2)
                        : palette.surfaceHigh,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 22,
                    color: selected ? accent : palette.textSecondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (description != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          description!,
                          maxLines: ThemeModeSelector.maxDescriptionLines,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: palette.textSecondary),
                        ),
                      ],
                    ],
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.check_circle_rounded, color: accent, size: 20),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
