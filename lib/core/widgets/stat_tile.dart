import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// A big number with a label and an optional one-line reason underneath.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.caption,
    this.valueColor,
  });

  final String label;
  final String value;
  final String? unit;
  final String? caption;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: theme.textTheme.labelMedium?.copyWith(color: muted)),
        const SizedBox(height: Space.xxs),
        Text.rich(
          TextSpan(
            text: value,
            style: theme.textTheme.headlineSmall?.copyWith(color: valueColor),
            children: [
              if (unit != null)
                TextSpan(
                  text: ' $unit',
                  style: theme.textTheme.titleSmall?.copyWith(color: muted),
                ),
            ],
          ),
        ),
        if (caption != null)
          Text(caption!,
              style: theme.textTheme.bodySmall?.copyWith(color: muted)),
      ],
    );
  }
}
