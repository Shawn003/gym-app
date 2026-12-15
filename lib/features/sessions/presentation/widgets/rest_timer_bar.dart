import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../rest_timer.dart';

/// Persistent rest countdown shown at the bottom of the active session while a
/// timer is running. Offers −15s, +15s and Skip.
class RestTimerBar extends ConsumerWidget {
  const RestTimerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timer = ref.watch(restTimerProvider);
    if (timer == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final mins = (timer.remaining ~/ 60).toString();
    final secs = (timer.remaining % 60).toString().padLeft(2, '0');

    return Material(
      color: theme.colorScheme.primaryContainer,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(
              value: timer.progress,
              backgroundColor: theme.colorScheme.primaryContainer,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  Icon(
                    Icons.timer_outlined,
                    color: theme.colorScheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Rest  $mins:$secs',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: timer.remaining > 1
                        ? () => ref.read(restTimerProvider.notifier).extend(-15)
                        : null,
                    child: const Text(
                      '−15s',
                      semanticsLabel: '15 seconds less rest',
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(restTimerProvider.notifier).extend(15),
                    child: const Text(
                      '+15s',
                      semanticsLabel: '15 seconds more rest',
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(restTimerProvider.notifier).skip(),
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
