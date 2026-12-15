import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../exercises/presentation/exercise_providers.dart';
import '../../exercises/presentation/widgets/muscle_exercise_picker.dart';
import '../../training/data/training_repository.dart';
import '../../training/domain/exercise_class.dart';
import '../../training/domain/progression.dart';
import '../../training/presentation/training_providers.dart';
import 'template_providers.dart';

/// Picks exercises to add to a template. Stays open so several can be added in
/// a row; each tap appends to the template and confirms with a snackbar.
class ExercisePickerScreen extends ConsumerStatefulWidget {
  const ExercisePickerScreen({super.key, required this.templateId});

  final int templateId;

  @override
  ConsumerState<ExercisePickerScreen> createState() =>
      _ExercisePickerScreenState();
}

class _ExercisePickerScreenState extends ConsumerState<ExercisePickerScreen> {
  /// Create a brand-new custom exercise and add it straight to this template.
  Future<void> _createNewExercise() async {
    final newId = await context.push<int>('/exercises/add');
    if (newId == null) return;
    await _addWithTargets(newId);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Added your new exercise to the template'),
        ),
      );
  }

  /// Adds the exercise with a rep range + rest that fit it: compound 6–10 /
  /// isolation 10–15, shifted to your usual reps if you've done it before.
  Future<void> _addWithTargets(int exerciseId) async {
    final ex = await ref.read(exerciseRepositoryProvider).findById(exerciseId);
    if (ex == null) return;
    final history = ref.read(sessionRecordsProvider).valueOrNull ?? const [];
    final recent = workingHistory(history, exerciseId).take(3);
    final range = repRangeFor(exerciseInfoOf(ex), [
      for (final h in recent)
        for (final s in h.sets) s.reps,
    ]);
    await ref
        .read(templateRepositoryProvider)
        .addItem(
          widget.templateId,
          exerciseId,
          targetSets: recent.isEmpty ? 3 : recent.first.sets.length.clamp(2, 5),
          repMin: range.repMin,
          repMax: range.repMax,
          restSec: range.restSec,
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
            await _addWithTargets(exerciseId);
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
