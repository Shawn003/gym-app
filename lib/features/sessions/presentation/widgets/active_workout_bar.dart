import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/tokens.dart';
import '../rest_timer.dart';
import '../session_providers.dart';

/// Shown above the tab bar while a workout is in progress, so leaving the
/// workout screen never loses it. Tap to resume; shows the rest timer too.
class ActiveWorkoutBar extends ConsumerWidget {
  const ActiveWorkoutBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(activeSessionProvider).valueOrNull;
    if (session == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final rest = ref.watch(restTimerProvider);
    final elapsed = DateTime.now().difference(session.createdAt).inMinutes;
    final scheme = theme.colorScheme;

    return Material(
      color: scheme.primaryContainer,
      child: InkWell(
        onTap: () => context.push('/session/${session.id}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.page,
            vertical: Space.m,
          ),
          child: Row(
            children: [
              Icon(Icons.fitness_center, color: scheme.onPrimaryContainer),
              const SizedBox(width: Space.m),
              Expanded(
                child: Text(
                  rest != null
                      ? 'Workout in progress · rest '
                            '${rest.remaining ~/ 60}:${(rest.remaining % 60).toString().padLeft(2, '0')}'
                      : 'Workout in progress · $elapsed min',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ),
              Text(
                'Resume',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onPrimaryContainer,
                ),
              ),
              Icon(Icons.chevron_right, color: scheme.onPrimaryContainer),
            ],
          ),
        ),
      ),
    );
  }
}
