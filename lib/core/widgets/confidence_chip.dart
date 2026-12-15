import 'package:flutter/material.dart';

import '../insights/confidence.dart';
import '../theme/app_theme.dart';

/// Small "low confidence: needs ~4 more sessions" label for thin-data
/// insights. Renders nothing when confidence is high.
class ConfidenceNote extends StatelessWidget {
  const ConfidenceNote(this.sufficiency, {super.key});

  final DataSufficiency sufficiency;

  @override
  Widget build(BuildContext context) {
    final note = sufficiency.note;
    if (note == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final color = sufficiency.level == Confidence.low
        ? StatusColors.of(context).warn
        : theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.info_outline, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(note,
              style: theme.textTheme.labelSmall?.copyWith(color: color)),
        ),
      ],
    );
  }
}
