import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import '../../../core/di/providers.dart';
import '../data/exercise_link_service.dart';
import '../data/exercise_repository.dart';
import '../domain/dataset_exercise.dart';
import '../domain/exercise_filter.dart';
import '../domain/library_builder.dart';
import '../domain/library_entry.dart';

final exerciseRepositoryProvider = Provider<ExerciseRepository>((ref) {
  return ExerciseRepository(ref.watch(appDatabaseProvider));
});

/// All exercises (reactive), alphabetised.
final allExercisesProvider = StreamProvider<List<Exercise>>((ref) {
  return ref.watch(exerciseRepositoryProvider).watchAll();
});

/// Current library filter (search text + muscle/equipment/custom toggles).
class ExerciseFilterController extends Notifier<ExerciseFilter> {
  @override
  ExerciseFilter build() => const ExerciseFilter();

  void setQuery(String query) => state = state.copyWith(query: query);

  void toggleMuscle(Muscle muscle) {
    final next = {...state.muscles};
    if (!next.remove(muscle)) next.add(muscle);
    state = state.copyWith(muscles: next);
  }

  void toggleEquipment(Equipment equipment) {
    final next = {...state.equipment};
    if (!next.remove(equipment)) next.add(equipment);
    state = state.copyWith(equipment: next);
  }

  void toggleCustomOnly() =>
      state = state.copyWith(customOnly: !state.customOnly);

  void clear() => state = const ExerciseFilter();
}

final exerciseFilterProvider =
    NotifierProvider<ExerciseFilterController, ExerciseFilter>(
      ExerciseFilterController.new,
    );

/// The filtered, ready-to-render library (saved + dataset-only entries).
final filteredEntriesProvider = Provider<List<LibraryEntry>>((ref) {
  final all = ref.watch(libraryEntriesProvider);
  final filter = ref.watch(exerciseFilterProvider);
  return applyEntryFilter(all, filter);
});

// ── Bundled dataset (free-exercise-db) ─────────────────────────────────────

const datasetAssetPath = 'assets/exercise_db/exercises.json';

/// Every entry in the bundled dataset, parsed once.
final datasetProvider = FutureProvider<List<DatasetExercise>>((ref) async {
  final raw = await rootBundle.loadString(datasetAssetPath);
  return (jsonDecode(raw) as List)
      .map((e) => DatasetExercise.fromJson(e as Map<String, dynamic>))
      .toList(growable: false);
});

/// Training entries only (stretches excluded).
final trainingDatasetProvider = Provider<List<DatasetExercise>>((ref) {
  final all = ref.watch(datasetProvider).valueOrNull ?? const [];
  return all.where((d) => d.isTraining).toList(growable: false);
});

final datasetByIdProvider = Provider<Map<String, DatasetExercise>>((ref) {
  return {for (final d in ref.watch(trainingDatasetProvider)) d.id: d};
});

final exerciseLinkServiceProvider = Provider<ExerciseLinkService>((ref) {
  return ExerciseLinkService(ref.watch(appDatabaseProvider));
});

/// Links built-in exercises to the dataset whenever there are unprocessed
/// ones (first launch after the update, or after restoring an older backup).
/// Watched by the app root so it runs in the background at startup.
final autoLinkProvider = FutureProvider<int>((ref) async {
  final training = ref.watch(trainingDatasetProvider);
  final exercises = ref.watch(allExercisesProvider).valueOrNull;
  if (training.isEmpty || exercises == null) return 0;
  final hasPending = exercises.any(
    (e) =>
        !e.isCustom &&
        e.linkStatus == LinkStatus.unlinked &&
        e.datasetId == null,
  );
  if (!hasPending) return 0;
  return ref.read(exerciseLinkServiceProvider).autoLink(training);
});

/// Exercise id → how many workouts/routines use it.
final exerciseUsageProvider = StreamProvider<Map<int, int>>((ref) {
  return ref.watch(exerciseRepositoryProvider).watchUsageCounts();
});

/// The whole library: saved exercises + unused dataset entries.
final libraryEntriesProvider = Provider<List<LibraryEntry>>((ref) {
  final saved = ref.watch(allExercisesProvider).valueOrNull ?? const [];
  return buildLibrary(saved, ref.watch(trainingDatasetProvider));
});

/// Exercises the user should match (or confirm) in the review screen.
final reviewQueueProvider = Provider<ReviewQueue>((ref) {
  return buildReviewQueue(
    saved: ref.watch(allExercisesProvider).valueOrNull ?? const [],
    usage: ref.watch(exerciseUsageProvider).valueOrNull ?? const {},
    training: ref.watch(trainingDatasetProvider),
  );
});
