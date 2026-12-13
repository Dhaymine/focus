import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class ProgressRing extends StatelessWidget {
  const ProgressRing({
    super.key,
    required this.value,
    this.size = 120,
    this.strokeWidth = 12,
    this.child,
    this.colors,
    this.trackColor,
  });

  /// 0.0 to 1.0
  final double value;
  final double size;
  final double strokeWidth;
  final Widget? child;

  /// Two or more gradient colors. Defaults to a solid emerald ring.
  final List<Color>? colors;
  final Color? trackColor;

  @override
  Widget build(BuildContext context) {
    final track =
        trackColor ?? Theme.of(context).colorScheme.surfaceContainerHighest;
    final accent = context.palette.selected;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _RingPainter(
              value: value.clamp(0.0, 1.0),
              trackColor: track,
              strokeWidth: strokeWidth,
              colors: colors ?? [accent, accent],
            ),
          ),
          if (child != null) child!,
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.value,
    required this.trackColor,
    required this.strokeWidth,
    required this.colors,
  });

  final double value;
  final Color trackColor;
  final double strokeWidth;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = trackColor;
    canvas.drawArc(rect, 0, 2 * math.pi, false, trackPaint);

    if (value <= 0) return;

    final cols = colors.length >= 2 ? colors : [colors.first, colors.first];
    final gradient = SweepGradient(
      startAngle: 0,
      endAngle: 2 * math.pi,
      colors: cols,
      transform: const GradientRotation(-math.pi / 2),
    );
    // The arc itself has flat ends. Round caps are drawn as two opaque dots:
    // a stroked round cap samples the sweep gradient *behind* the start angle,
    // which wraps around to the last (often lighter or translucent) color and
    // produced a half-faded dot at 12 o'clock.
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt
      ..shader = gradient.createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * value, false, arcPaint);

    final radius = rect.width / 2;
    final center = rect.center;
    Offset at(double fraction) {
      final a = -math.pi / 2 + 2 * math.pi * fraction;
      return center + Offset(math.cos(a), math.sin(a)) * radius;
    }

    final dot = Paint()..style = PaintingStyle.fill;
    // Opaque end color so the dot never shows the arc through it.
    final end = _sample(cols, value);
    if (end.a < 1) {
      // Translucent colors would double-paint over the arc: skip the dots.
      return;
    }
    canvas.drawCircle(at(value), strokeWidth / 2, dot..color = end);
    canvas.drawCircle(at(0), strokeWidth / 2, dot..color = cols.first);
  }

  static Color _sample(List<Color> cols, double t) {
    if (cols.length == 1) return cols.first;
    final x = t.clamp(0.0, 1.0) * (cols.length - 1);
    final i = x.floor().clamp(0, cols.length - 2);
    return Color.lerp(cols[i], cols[i + 1], x - i)!;
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.value != value ||
      old.trackColor != trackColor ||
      old.strokeWidth != strokeWidth ||
      old.colors != colors;
}
