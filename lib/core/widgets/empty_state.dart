import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// An empty state that says what to do next — never just "nothing here".
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Inline (inside a card) rather than centred on a whole screen.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          compact ? CrossAxisAlignment.start : CrossAxisAlignment.center,
      children: [
        Icon(icon,
            size: compact ? 28 : 48, color: theme.colorScheme.primary),
        const SizedBox(height: Space.m),
        Text(title,
            textAlign: compact ? TextAlign.start : TextAlign.center,
            style: theme.textTheme.titleMedium),
        const SizedBox(height: Space.xs),
        Text(
          message,
          textAlign: compact ? TextAlign.start : TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: Space.l),
          FilledButton.tonal(
            style: FilledButton.styleFrom(minimumSize: const Size(0, Tap.min)),
            onPressed: onAction,
            child: Text(actionLabel!),
          ),
        ],
      ],
    );
    if (compact) return body;
    return Center(
      child: Padding(padding: const EdgeInsets.all(Space.xxl), child: body),
    );
  }
}
