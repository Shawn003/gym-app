import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../exercises/presentation/exercise_providers.dart';
import '../../exercises/presentation/widgets/muscle_exercise_picker.dart';
import 'session_providers.dart';

/// Adds exercises to an in-progress session. Stays open for adding several.
class SessionExercisePickerScreen extends ConsumerStatefulWidget {
  const SessionExercisePickerScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  ConsumerState<SessionExercisePickerScreen> createState() =>
      _SessionExercisePickerScreenState();
}

class _SessionExercisePickerScreenState
    extends ConsumerState<SessionExercisePickerScreen> {
  /// Create a brand-new custom exercise and add it straight to this workout.
  Future<void> _createNewExercise() async {
    final newId = await context.push<int>('/exercises/add');
    if (newId == null) return;
    await ref
        .read(sessionRepositoryProvider)
        .addExercise(widget.sessionId, newId);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Added your new exercise to the workout')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final asyncAll = ref.watch(allExercisesProvider);
    final entries = ref.watch(libraryEntriesProvider);
    final usage = ref.watch(exerciseUsageProvider).valueOrNull ?? const {};
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add exercise'),
        actions: [
          TextButton.icon(
            onPressed: _createNewExercise,
            icon: const Icon(Icons.add),
            label: const Text('New'),
          ),
        ],
      ),
      body: asyncAll.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (_) => MuscleExercisePicker(
          entries: entries,
          usage: usage,
          onEntryTap: (entry) async {
            final exerciseId = await ref
                .read(exerciseLinkServiceProvider)
                .exerciseIdFor(entry);
            await ref
                .read(sessionRepositoryProvider)
                .addExercise(widget.sessionId, exerciseId);
            if (!context.mounted) return;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  duration: const Duration(milliseconds: 900),
                  content: Text('Added ${entry.name}'),
                ),
              );
          },
        ),
      ),
    );
  }
}
