import 'package:flutter/material.dart';

import '../../core/localization/regional.dart';
import '../../core/theme/app_colors.dart';

/// One language the user can choose, with its own name in its own language.
class LanguageOption {
  const LanguageOption(this.code, this.name, this.locale);

  /// Stored value (`en`, `ar_MA`...); empty for "follow the system".
  final String code;
  final String name;
  final Locale? locale;
}

/// Every language the app offers, in menu order. Arabic (Morocco) reuses the
/// Arabic translation; it only changes digits and the first day of the week.
const List<LanguageOption> languageOptions = [
  LanguageOption('en', 'English', Locale('en')),
  LanguageOption('fr', 'Français', Locale('fr')),
  LanguageOption('ar', 'العربية', Locale('ar')),
  LanguageOption('ar_MA', 'العربية (المغرب)', arabicMorocco),
  LanguageOption('es', 'Español', Locale('es')),
];

/// Compact language picker: the current language is shown in one control and
/// the full list opens in a menu when it is tapped.
class LanguageSelector extends StatelessWidget {
  const LanguageSelector({
    super.key,
    required this.value,
    required this.systemLabel,
    required this.onChanged,
  });

  /// The chosen locale, or null to follow the system language.
  final Locale? value;
  final String systemLabel;
  final ValueChanged<Locale?> onChanged;

  static const String _systemCode = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.palette;

    final current = value == null ? _systemCode : localeToCode(value!);
    // An unknown saved language is shown as "System" rather than as a blank.
    final selected =
        current == _systemCode || languageOptions.any((o) => o.code == current)
        ? current
        : _systemCode;

    final entries = <(String, String)>[
      (_systemCode, systemLabel),
      for (final o in languageOptions) (o.code, o.name),
    ];

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: palette.border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            key: const ValueKey('language-dropdown'),
            value: selected,
            isExpanded: true,
            borderRadius: BorderRadius.circular(12),
            dropdownColor: theme.colorScheme.surface,
            padding: const EdgeInsetsDirectional.only(start: 14, end: 8),
            icon: Icon(Icons.expand_more_rounded, color: palette.textSecondary),
            focusColor: Colors.transparent,
            itemHeight: 48,
            // What stays on the Settings screen: only the chosen language.
            selectedItemBuilder: (context) => [
              for (final e in entries)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    e.$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
            items: [
              for (final e in entries)
                DropdownMenuItem<String>(
                  value: e.$1,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          e.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: e.$1 == selected
                                ? FontWeight.w700
                                : FontWeight.w400,
                            color: e.$1 == selected
                                ? palette.selectedText
                                : theme.colorScheme.onSurface,
                          ),
                        ),
                      ),
                      if (e.$1 == selected)
                        Icon(
                          Icons.check_rounded,
                          size: 20,
                          color: palette.selectedText,
                        ),
                    ],
                  ),
                ),
            ],
            onChanged: (code) {
              if (code == null) return;
              onChanged(code == _systemCode ? null : localeFromCode(code));
            },
          ),
        ),
      ),
    );
  }
}
