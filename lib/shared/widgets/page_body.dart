import 'package:flutter/material.dart';

/// Scrollable page content, centered with a maximum width on large screens.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.controller});

  final List<Widget> children;

  /// Lets a screen scroll back to the top (e.g. to reveal a form error).
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: ListView(
          controller: controller,
          padding: const EdgeInsets.all(20),
          children: children,
        ),
      ),
    );
  }
}
