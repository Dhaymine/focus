import 'package:flutter/material.dart';

import '../../core/utils/responsive.dart';

/// Scrollable page content. Centered with a maximum width; on large desktop
/// windows (maximized / full screen) the maximum grows so the content uses the
/// available width, and icons, cards and (with [scaleText]) text grow gently
/// with it. Phone and normal windows keep the original layout.
class PageBody extends StatelessWidget {
  const PageBody({
    super.key,
    required this.children,
    this.controller,
    this.scaleText = false,
  });

  final List<Widget> children;

  /// Lets a screen scroll back to the top (e.g. to reveal a form error).
  final ScrollController? controller;

  /// Also enlarge text on wide desktop windows (Home, Statistics).
  final bool scaleText;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: DesktopLayout.maxContentWidth(context, 1100),
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final s = DesktopLayout.scaleFor(c.maxWidth);
            Widget list = ListView(
              controller: controller,
              padding: EdgeInsets.all(s == 1.0 ? 20 : 20 + (s - 1) * 20),
              children: children,
            );
            if (s == 1.0) return list;
            if (scaleText) {
              final mq = MediaQuery.of(context);
              list = MediaQuery(
                data: mq.copyWith(
                  textScaler: TextScaler.linear(
                    mq.textScaler.scale(1) * (1 + (s - 1) * 0.7),
                  ),
                ),
                child: list,
              );
            }
            return ContentScale(scale: s, child: list);
          },
        ),
      ),
    );
  }
}
