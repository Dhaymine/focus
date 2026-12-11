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

    final tiles = [
      for (final o in options)
        _ThemeOptionTile(
          icon: o.$2,
          title: o.$3,
          description: o.$4,
          selected: value == o.$1,
          onTap: () => onChanged(o.$1),
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= sideBySideMinWidth) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < tiles.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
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
  final String description;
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
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        description,
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: palette.textSecondary),
                      ),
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
