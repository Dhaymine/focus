import 'package:flutter/material.dart';

import '../../core/routing/shell_scope.dart';

/// "Add" floating button: a compact round Plus button on the mobile layout
/// (the label becomes its tooltip / accessibility label) and an extended
/// button with icon and text on desktop.
class AddActionButton extends StatelessWidget {
  const AddActionButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (ShellScope.usesBottomNavOf(context)) {
      return FloatingActionButton(
        onPressed: onPressed,
        tooltip: label,
        child: const Icon(Icons.add_rounded),
      );
    }
    return FloatingActionButton.extended(
      onPressed: onPressed,
      icon: const Icon(Icons.add_rounded),
      label: Text(label),
    );
  }
}
