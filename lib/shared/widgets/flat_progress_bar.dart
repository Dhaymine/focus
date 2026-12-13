import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Horizontal progress bar with rounded ends and no stop-indicator dot or
/// gap (Material 3's [LinearProgressIndicator] draws both, which looked like
/// a stray dot at the end of the track).
class FlatProgressBar extends StatelessWidget {
  const FlatProgressBar({
    super.key,
    required this.value,
    this.height = 10,
    this.color,
    this.trackColor,
  });

  final double value;
  final double height;
  final Color? color;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final fill = color ?? context.palette.selected;
    final track =
        trackColor ?? Theme.of(context).colorScheme.surfaceContainerHighest;
    final v = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: track),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: v,
                heightFactor: 1,
                child: ColoredBox(color: fill),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
