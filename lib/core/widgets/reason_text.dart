import 'package:flutter/material.dart';

/// The one-line "why" under a number. Every number the app shows has one.
class ReasonText extends StatelessWidget {
  const ReasonText(this.text, {super.key, this.color, this.maxLines = 3});

  final String text;
  final Color? color;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodySmall?.copyWith(
        color: color ?? theme.colorScheme.onSurfaceVariant,
        height: 1.35,
      ),
    );
  }
}
