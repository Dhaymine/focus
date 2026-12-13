import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/update_controller.dart';

/// The one red update dot: static, 10 px, red, with a thin ring in the
/// surface color. Used by the Settings gear and the Manage Updates item.
class UpdateDot extends StatelessWidget {
  const UpdateDot({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 10,
    height: 10,
    decoration: BoxDecoration(
      color: Colors.red,
      shape: BoxShape.circle,
      border: Border.all(
        color: Theme.of(context).colorScheme.surface,
        width: 1.5,
      ),
    ),
  );
}

/// Puts [UpdateDot] on the corner of [child] while an update is available.
/// Reads the shared update state, so every dot in the app agrees.
class UpdateDotBadge extends ConsumerWidget {
  const UpdateDotBadge({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final show = ref.watch(updateProvider.select((s) => s.hasUpdate));
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (show)
          const PositionedDirectional(
            top: -2,
            end: -3,
            child: UpdateDot(key: ValueKey('update-dot')),
          ),
      ],
    );
  }
}
