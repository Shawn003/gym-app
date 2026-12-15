import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import 'dataset_exercise.dart';
import 'dataset_mapping.dart';

/// One row of the exercise library: either a saved [exercise] (optionally
/// linked to a [dataset] entry for images/instructions) or a [dataset] entry
/// the user hasn't used yet. Unused entries become real exercise rows the
/// first time they're added to a workout or routine.
class LibraryEntry {
  const LibraryEntry.saved(Exercise this.exercise, {this.dataset});
  const LibraryEntry.unsaved(DatasetExercise this.dataset) : exercise = null;

  final Exercise? exercise;
  final DatasetExercise? dataset;

  bool get isSaved => exercise != null;

  String get name => exercise?.name ?? dataset!.name;
  Equipment get equipment => exercise?.equipment ?? equipmentOf(dataset!);
  List<Muscle> get primaryMuscles =>
      exercise?.primaryMuscles ?? primaryMusclesOf(dataset!);
  List<Muscle> get secondaryMuscles =>
      exercise?.secondaryMuscles ?? secondaryMusclesOf(dataset!);
  bool get isCustom => exercise?.isCustom ?? false;

  /// First image asset path, if the entry has pictures.
  String? get thumbnail {
    final images = dataset?.imageAssets ?? const <String>[];
    return images.isEmpty ? null : images.first;
  }

  /// Stable key for lists: saved rows by id, unsaved entries by dataset id.
  String get key => isSaved ? 'ex:${exercise!.id}' : 'db:${dataset!.id}';
}
