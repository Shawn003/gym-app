/// One entry of the bundled free-exercise-db dataset
/// (assets/exercise_db/exercises.json, Unlicense). Pure data — the raw
/// dataset vocabulary is kept as-is; see `dataset_mapping.dart` for the
/// translation into the app's [Muscle] / [Equipment] enums.
class DatasetExercise {
  const DatasetExercise({
    required this.id,
    required this.name,
    this.force,
    this.level,
    this.mechanic,
    this.equipment,
    this.primaryMuscles = const [],
    this.secondaryMuscles = const [],
    this.instructions = const [],
    this.category,
    this.images = const [],
  });

  factory DatasetExercise.fromJson(Map<String, dynamic> json) =>
      DatasetExercise(
        id: json['id'] as String,
        name: json['name'] as String,
        force: json['force'] as String?,
        level: json['level'] as String?,
        mechanic: json['mechanic'] as String?,
        equipment: json['equipment'] as String?,
        primaryMuscles: _strings(json['primaryMuscles']),
        secondaryMuscles: _strings(json['secondaryMuscles']),
        instructions: _strings(json['instructions']),
        category: json['category'] as String?,
        images: _strings(json['images']),
      );

  final String id;
  final String name;

  /// push / pull / static.
  final String? force;

  /// beginner / intermediate / expert.
  final String? level;

  /// compound / isolation.
  final String? mechanic;

  /// e.g. "barbell", "body only", "e-z curl bar".
  final String? equipment;

  /// e.g. "quadriceps", "middle back", "shoulders".
  final List<String> primaryMuscles;
  final List<String> secondaryMuscles;

  /// Numbered steps, in order.
  final List<String> instructions;

  /// strength / stretching / plyometrics / cardio / …
  final String? category;

  /// Flat file names inside [imageDir], usually two frames (start / end).
  final List<String> images;

  static const imageDir = 'assets/exercise_db/img';

  List<String> get imageAssets => [for (final f in images) '$imageDir/$f'];

  /// Stretches are excluded from the training library.
  bool get isTraining => category != 'stretching';
}

List<String> _strings(Object? value) =>
    value is List ? value.whereType<String>().toList() : const [];
