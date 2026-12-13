import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/session_name_controller.dart';
import '../../../core/localization/generated/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/palette_presets.dart';
import '../../../shared/widgets/flat_progress_bar.dart';
import '../../../shared/widgets/progress_ring.dart';
import '../data/appearance_controller.dart';
import '../data/timer_controller.dart';
import '../domain/timer_appearance.dart';
import '../domain/timer_snapshot.dart';
import 'segment_labels.dart';

/// Timer bound to the live providers. Rebuilds four times per second.
class LiveTimerView extends ConsumerWidget {
  const LiveTimerView({super.key, this.height, this.borderRadius = 28});

  final double? height;
  final double borderRadius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final snap = ref.watch(timerControllerProvider);
    final appearance = ref.watch(appearanceProvider);
    final nowMs =
        ref.watch(timerClockProvider).valueOrNull ??
        DateTime.now().millisecondsSinceEpoch;
    return TimerView(
      snapshot: snap,
      nowMs: nowMs,
      appearance: appearance,
      label: segmentTitle(
        l10n,
        snap.segment.type,
        ref.watch(studyNameProvider),
      ),
      height: height,
      borderRadius: borderRadius,
    );
  }
}

class TimerView extends StatelessWidget {
  const TimerView({
    super.key,
    required this.snapshot,
    required this.nowMs,
    required this.appearance,
    required this.label,
    this.height,
    this.borderRadius = 28,
  });

  final TimerSnapshot snapshot;
  final int nowMs;
  final TimerAppearance appearance;
  final String label;
  final double? height;
  final double borderRadius;

  /// Near-black or white, whichever reads better on [bg].
  @visibleForTesting
  static Color readableOn(Color bg) => onColor(bg);

  static String format(int ms) {
    final totalSec = (ms / 1000).ceil();
    final h = totalSec ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    final s = totalSec % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    if (appearance.themeId == TimerThemes.autoId) {
      // Auto: walk through every theme by itself.
      return AutoThemeCycle(
        builder: (id) => TimerView(
          key: ValueKey(id),
          snapshot: snapshot,
          nowMs: nowMs,
          appearance: appearance.copyWith(themeId: id),
          label: label,
          height: height,
          borderRadius: borderRadius,
        ),
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final timerTheme = TimerThemes.byId(appearance.themeId);

    var bg = appearance.background;
    final photo = appearance.photoPath;
    if (bg == TimerBackground.photo && (photo == null || photo.isEmpty)) {
      bg = TimerBackground.gradient;
    }
    final plain = bg == TimerBackground.plain;
    final palette = context.palette;
    final plainColor = appearance.plainColorValue != null
        ? Color(appearance.plainColorValue!)
        : null;
    final plainFill = plainColor ?? scheme.surface;
    // Text on a custom solid color is chosen by contrast; on the automatic
    // surface it follows the theme.
    final onColor = plain
        ? (plainColor != null ? readableOn(plainColor) : scheme.onSurface)
        : Colors.white;
    // Automatic: derived from the global palette. Custom: the user's color,
    // kept across palette changes.
    final accent = appearance.accentValue != null
        ? Color(appearance.accentValue!)
        : (plain ? palette.selected : timerThemeAccent(timerTheme, palette));

    final remaining = snapshot.remainingMs(nowMs);
    final progress = snapshot.progress(nowMs);
    final timeText = format(remaining);

    TextStyle digits(double size, FontWeight weight) => TextStyle(
      fontSize: size * appearance.fontScale,
      fontWeight: weight,
      color: onColor,
      fontFamily: TimerFonts.family(appearance.fontId),
      fontFamilyFallback: TimerFonts.fallback(appearance.fontId),
      fontFeatures: const [FontFeature.tabularFigures()],
      height: 1.0,
    );

    final labelText = Text(
      label,
      style: TextStyle(
        color: onColor.withValues(alpha: 0.85),
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    );

    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        color: plain ? plainFill : null,
        gradient: bg == TimerBackground.gradient
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: timerThemeColors(timerTheme, palette),
              )
            : null,
        image: bg == TimerBackground.photo
            ? DecorationImage(
                image: FileImage(File(photo!)),
                fit: BoxFit.cover,
                colorFilter: ColorFilter.mode(
                  Colors.black.withValues(alpha: 0.45),
                  BlendMode.darken,
                ),
                onError: (_, __) {},
              )
            : null,
        border: plain
            ? Border.all(color: scheme.outline.withValues(alpha: 0.12))
            : null,
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final h = c.maxHeight.isFinite ? c.maxHeight : 360.0;
          final short = math.min(c.maxWidth, h);
          // Room left inside the 16 dp padding around the content. The ring
          // may never be larger than this, otherwise its edge is cut off by
          // the card (small mini window, short landscape screens).
          final room = math.max(0.0, short - 32);
          final side = math.min((short * 0.78).clamp(150.0, 360.0), room);

          final Widget content;
          switch (appearance.style) {
            case TimerStyle.circular:
              final inner = Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  labelText,
                  const SizedBox(height: 8),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(timeText, style: digits(56, FontWeight.w700)),
                  ),
                ],
              );
              content = appearance.showRing
                  ? ProgressRing(
                      value: progress,
                      size: side,
                      strokeWidth: side * 0.06,
                      colors: [
                        accent,
                        Color.alphaBlend(
                          Colors.white.withValues(alpha: 0.28),
                          accent,
                        ),
                      ],
                      trackColor: onColor.withValues(alpha: 0.15),
                      child: Padding(
                        padding: EdgeInsets.all(side * 0.14),
                        // Scales the label + time down with the ring instead
                        // of overflowing it.
                        child: FittedBox(fit: BoxFit.scaleDown, child: inner),
                      ),
                    )
                  : inner;
            case TimerStyle.digital:
              content = Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  labelText,
                  const SizedBox(height: 12),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(timeText, style: digits(88, FontWeight.w800)),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: math.min(side * 1.2, c.maxWidth * 0.7),
                    child: FlatProgressBar(
                      value: progress,
                      height: 8,
                      color: accent,
                      trackColor: onColor.withValues(alpha: 0.15),
                    ),
                  ),
                ],
              );
            case TimerStyle.minimal:
              content = Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(timeText, style: digits(64, FontWeight.w300)),
                  ),
                  const SizedBox(height: 10),
                  labelText,
                ],
              );
          }

          return Center(
            child: Padding(padding: const EdgeInsets.all(16), child: content),
          );
        },
      ),
    );
  }
}

/// Cycles through every Focus theme on its own (the Auto theme), fading from
/// one to the next.
class AutoThemeCycle extends StatefulWidget {
  const AutoThemeCycle({
    super.key,
    required this.builder,
    this.interval = const Duration(seconds: 15),
  });

  final Widget Function(String themeId) builder;
  final Duration interval;

  @override
  State<AutoThemeCycle> createState() => _AutoThemeCycleState();
}

class _AutoThemeCycleState extends State<AutoThemeCycle> {
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % TimerThemes.all.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 900),
      child: widget.builder(TimerThemes.all[_index].id),
    );
  }
}
