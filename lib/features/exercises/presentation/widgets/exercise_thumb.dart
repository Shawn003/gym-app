import 'package:flutter/material.dart';

/// Small rounded exercise picture for lists. Falls back to an icon when the
/// exercise has no image (custom/unlinked exercises).
class ExerciseThumb extends StatelessWidget {
  const ExerciseThumb({super.key, required this.asset, this.size = 56});

  /// Asset path, or null for the placeholder.
  final String? asset;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final placeholder = Container(
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(
        Icons.fitness_center,
        size: size * 0.45,
        color: scheme.onSurfaceVariant,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox.square(
        dimension: size,
        child: asset == null
            ? placeholder
            : Image.asset(
                asset!,
                fit: BoxFit.cover,
                // Decode at display size — keeps long lists light on memory.
                cacheWidth: (size * MediaQuery.devicePixelRatioOf(context))
                    .round(),
                errorBuilder: (_, _, _) => placeholder,
              ),
      ),
    );
  }
}
