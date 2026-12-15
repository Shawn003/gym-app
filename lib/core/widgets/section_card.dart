import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// The standard content card: optional icon + title row, optional trailing
/// action, then content. Used by every screen for a consistent rhythm.
class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    this.title,
    this.icon,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.all(Space.l),
    required this.child,
  });

  final String? title;
  final IconData? icon;
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 20, color: theme.colorScheme.primary),
                  const SizedBox(width: Space.s),
                ],
                Expanded(
                  child: Text(title!, style: theme.textTheme.titleMedium),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: Space.m),
          ],
          child,
        ],
      ),
    );
    return Card(
      margin: EdgeInsets.zero,
      child: onTap == null
          ? content
          : InkWell(onTap: onTap, child: content),
    );
  }
}
