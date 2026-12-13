import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/generated/app_localizations.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../core/localization/ui_strings.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/color_choices.dart';
import '../../../shared/widgets/rect_choice_row.dart';
import '../../../shared/widgets/subtle_choice_chip.dart';
import '../../../shared/widgets/page_body.dart';
import '../data/appearance_controller.dart';
import '../domain/timer_appearance.dart';
import 'timer_view.dart';

/// Quick Uni background colors (the full picker is behind the "+" button).
const plainChoices = <Color>[
  Color(0xFF111111),
  Color(0xFF1E293B),
  Color(0xFF14532D),
  Color(0xFF4C1D95),
  Color(0xFF7F1D1D),
  Color(0xFFF5F5F4),
  Color(0xFFFEF3C7),
  Color(0xFFDBEAFE),
];

class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final ui = UiStrings.of(context);
    final palette = context.palette;
    final a = ref.watch(appearanceProvider);
    final ctl = ref.read(appearanceProvider.notifier);

    String themeName(String id) => switch (id) {
      'aurora' => l10n.tmAurora,
      'midnight' => l10n.tmMidnight,
      'sunset' => l10n.tmSunset,
      'forest' => l10n.tmForest,
      'mono' => l10n.tmMono,
      _ => TimerThemes.paletteName(id) ?? id,
    };

    String fontName(String id) => switch (id) {
      'mono' => l10n.fontMono,
      'serif' => l10n.fontSerif,
      _ => l10n.fontDefault,
    };

    Widget title(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: Text(l10n.appearanceSettings)),
      body: PageBody(
        children: [
          const LiveTimerView(height: 280),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title(l10n.timerStyle),
                RectChoiceRow<TimerStyle>(
                  items: [
                    (TimerStyle.circular, l10n.styleCircular),
                    (TimerStyle.digital, l10n.styleDigital),
                    (TimerStyle.minimal, l10n.styleMinimal),
                  ],
                  value: a.style,
                  onChanged: (v) => ctl.update(a.copyWith(style: v)),
                ),
                if (a.style == TimerStyle.circular)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.showRing),
                    value: a.showRing,
                    onChanged: (v) => ctl.update(a.copyWith(showRing: v)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title(l10n.backgroundLabel),
                RectChoiceRow<TimerBackground>(
                  items: [
                    (TimerBackground.plain, l10n.bgPlain),
                    (TimerBackground.gradient, l10n.bgGradient),
                    (TimerBackground.photo, l10n.bgPhoto),
                  ],
                  value: a.background,
                  onChanged: (next) {
                    if (next == TimerBackground.photo &&
                        (a.photoPath == null || a.photoPath!.isEmpty)) {
                      ctl.pickPhoto();
                    } else {
                      ctl.update(a.copyWith(background: next));
                    }
                  },
                ),
                if (a.background == TimerBackground.plain) ...[
                  const SizedBox(height: 14),
                  Text(ui.t('uniColor'), style: theme.textTheme.titleSmall),
                  const SizedBox(height: 8),
                  ColorChoices(
                    palette: plainChoices,
                    value: a.plainColorValue,
                    size: 32,
                    unselectedBorder: theme.colorScheme.outline.withValues(
                      alpha: 0.3,
                    ),
                    defaultPickerColor: theme.colorScheme.surface,
                    onChanged: (c) =>
                        ctl.update(a.copyWith(plainColorValue: c)),
                    leading: [
                      SubtleChoiceChip(
                        label: ui.t('uniColorAuto'),
                        selected: a.plainColorValue == null,
                        onSelected: () =>
                            ctl.update(a.copyWith(clearPlainColor: true)),
                      ),
                    ],
                  ),
                ],
                if (a.background == TimerBackground.photo) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await ctl.pickPhoto();
                      if (ok == false && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(l10n.importFailed)),
                        );
                      }
                    },
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(l10n.choosePhoto),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title(l10n.timerThemeLabel),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    SubtleChoiceChip(
                      label: l10n.accentAuto,
                      leading: Container(
                        width: 18,
                        height: 18,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: SweepGradient(
                            colors: [
                              Color(0xFF16866A),
                              Color(0xFFE69A45),
                              Color(0xFFA93658),
                              Color(0xFF176B87),
                              Color(0xFF16866A),
                            ],
                          ),
                        ),
                      ),
                      selected: a.themeId == TimerThemes.autoId,
                      onSelected: () =>
                          ctl.update(a.copyWith(themeId: TimerThemes.autoId)),
                    ),
                    for (final t in TimerThemes.all)
                      SubtleChoiceChip(
                        leading: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: timerThemeColors(t, palette),
                            ),
                          ),
                        ),
                        label: themeName(t.id),
                        selected: a.themeId == t.id,
                        onSelected: () => ctl.update(a.copyWith(themeId: t.id)),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                title(l10n.accentColor),
                ColorChoices(
                  palette: accentChoices,
                  value: a.accentValue,
                  size: 32,
                  unselectedBorder: theme.colorScheme.outline.withValues(
                    alpha: 0.3,
                  ),
                  onChanged: (c) => ctl.update(a.copyWith(accentValue: c)),
                  leading: [
                    SubtleChoiceChip(
                      label: l10n.accentAuto,
                      selected: a.accentValue == null,
                      onSelected: () =>
                          ctl.update(a.copyWith(clearAccent: true)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title(l10n.fontLabel),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final id in TimerFonts.ids)
                      SubtleChoiceChip(
                        label: fontName(id),
                        selected: a.fontId == id,
                        onSelected: () => ctl.update(a.copyWith(fontId: id)),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                title(l10n.fontSize),
                Slider(
                  value: a.fontScale,
                  min: 0.7,
                  max: 1.5,
                  divisions: 8,
                  label: '${(a.fontScale * 100).round()}%',
                  onChanged: (v) => ctl.update(a.copyWith(fontScale: v)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
