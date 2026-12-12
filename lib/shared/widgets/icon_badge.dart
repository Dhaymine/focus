import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// High-contrast icon badge for general-purpose cards (statistics tiles and
/// similar): a dark badge with a white icon in the light theme, a light badge
/// with a dark icon in the dark theme.
class AppIconBadge extends StatelessWidget {
  const AppIconBadge({
    super.key,
    required this.icon,
    this.size = 44,
    this.iconSize = 24,
    this.radius = 14,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        // Near-black in light, near-white in dark.
        color: palette.textPrimary,
        borderRadius: BorderRadius.circular(radius),
      ),
      // The card surface color: white in light, dark in dark.
      child: Icon(icon, size: iconSize, color: palette.surface),
    );
  }
}
