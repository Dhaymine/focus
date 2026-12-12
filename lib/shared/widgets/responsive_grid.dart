import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Lays children out in as many equal columns as fit [minItemWidth].
///
/// With [balanced] the column count is chosen to avoid a last row holding a
/// single orphan card and to keep cards from becoming too wide, and every row
/// gets the same height. The default keeps the original behavior.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({
    super.key,
    required this.children,
    this.minItemWidth = 300,
    this.spacing = 16,
    this.balanced = false,
    this.maxItemWidth,
  });

  final List<Widget> children;
  final double minItemWidth;
  final double spacing;
  final bool balanced;

  /// Widest a card may get in balanced mode. Defaults to twice
  /// [minItemWidth].
  final double? maxItemWidth;

  /// Number of columns for [count] items in [width] pixels.
  ///
  /// Starts from the most columns that fit [minItemWidth] and prefers the
  /// arrangement with the fewest empty cells in the last row. Avoiding a
  /// single card alone on the last row matters most, then keeping cards no
  /// wider than [maxItemWidth]. On equal footing, more columns win.
  static int balancedColumns({
    required int count,
    required double width,
    required double minItemWidth,
    double spacing = 16,
    double? maxItemWidth,
  }) {
    final fit = math.max(1, ((width + spacing) / (minItemWidth + spacing)).floor());
    final limit = math.max(1, math.min(fit, count));
    final cap = maxItemWidth ?? minItemWidth * 2;
    var best = limit;
    var bestScore = double.infinity;
    for (var c = limit; c >= 1; c--) {
      final itemWidth = (width - spacing * (c - 1)) / c;
      final rem = count % c;
      final empty = rem == 0 ? 0 : c - rem;
      final orphan = c > 1 && rem == 1 ? 100 : 0;
      // Cards wider than the cap are worse than empty cells, but a lone
      // orphan card is worse still.
      final tooWide = c < limit && itemWidth > cap ? 50 : 0;
      final score = (orphan + tooWide + empty).toDouble();
      if (score < bestScore) {
        best = c;
        bestScore = score;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        if (balanced) {
          final columns = balancedColumns(
            count: children.length,
            width: width,
            minItemWidth: minItemWidth,
            spacing: spacing,
            maxItemWidth: maxItemWidth,
          );
          final itemWidth = (width - spacing * (columns - 1)) / columns;
          final rows = <Widget>[];
          for (var i = 0; i < children.length; i += columns) {
            final slice =
                children.sublist(i, math.min(i + columns, children.length));
            rows.add(
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = 0; j < slice.length; j++) ...[
                      if (j > 0) SizedBox(width: spacing),
                      SizedBox(width: itemWidth, child: slice[j]),
                    ],
                  ],
                ),
              ),
            );
          }
          return Column(
            children: [
              for (var r = 0; r < rows.length; r++) ...[
                if (r > 0) SizedBox(height: spacing),
                rows[r],
              ],
            ],
          );
        }

        final columns = math.max(
          1,
          ((width + spacing) / (minItemWidth + spacing)).floor(),
        );
        final itemWidth = (width - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}
