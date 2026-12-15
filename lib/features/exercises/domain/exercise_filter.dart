import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import 'library_entry.dart';

/// Immutable, serialisable description of the active exercise-library filter.
class ExerciseFilter {
  const ExerciseFilter({
    this.query = '',
    this.muscles = const {},
    this.equipment = const {},
    this.customOnly = false,
  });

  /// Free-text search over the exercise name (case-insensitive substring).
  final String query;

  /// Match if ANY of these muscles is primary OR secondary (empty = no filter).
  final Set<Muscle> muscles;

  /// Match if the exercise uses ONE of these equipment types (empty = all).
  final Set<Equipment> equipment;

  /// When true, only user-created exercises are shown.
  final bool customOnly;

  bool get isActive =>
      query.trim().isNotEmpty ||
      muscles.isNotEmpty ||
      equipment.isNotEmpty ||
      customOnly;

  int get activeCount =>
      (query.trim().isEmpty ? 0 : 1) +
      muscles.length +
      equipment.length +
      (customOnly ? 1 : 0);

  ExerciseFilter copyWith({
    String? query,
    Set<Muscle>? muscles,
    Set<Equipment>? equipment,
    bool? customOnly,
  }) => ExerciseFilter(
    query: query ?? this.query,
    muscles: muscles ?? this.muscles,
    equipment: equipment ?? this.equipment,
    customOnly: customOnly ?? this.customOnly,
  );
}

/// Pure predicate — true if [exercise] passes [filter]. No I/O; unit-testable.
bool matchesFilter(Exercise exercise, ExerciseFilter filter) => matchesFields(
  filter,
  name: exercise.name,
  equipment: exercise.equipment,
  primaryMuscles: exercise.primaryMuscles,
  secondaryMuscles: exercise.secondaryMuscles,
  isCustom: exercise.isCustom,
);

/// Same as [matchesFilter], for a library entry (saved or dataset-only).
bool matchesEntry(LibraryEntry entry, ExerciseFilter filter) => matchesFields(
  filter,
  name: entry.name,
  equipment: entry.equipment,
  primaryMuscles: entry.primaryMuscles,
  secondaryMuscles: entry.secondaryMuscles,
  isCustom: entry.isCustom,
);

bool matchesFields(
  ExerciseFilter filter, {
  required String name,
  required Equipment equipment,
  required List<Muscle> primaryMuscles,
  required List<Muscle> secondaryMuscles,
  required bool isCustom,
}) {
  final query = filter.query.trim().toLowerCase();
  if (query.isNotEmpty && !name.toLowerCase().contains(query)) return false;
  if (filter.equipment.isNotEmpty && !filter.equipment.contains(equipment)) {
    return false;
  }
  if (filter.muscles.isNotEmpty) {
    final worked = {...primaryMuscles, ...secondaryMuscles};
    if (!filter.muscles.any(worked.contains)) return false;
  }
  if (filter.customOnly && !isCustom) return false;
  return true;
}

/// Applies [filter] to [all], preserving input order.
List<Exercise> applyExerciseFilter(List<Exercise> all, ExerciseFilter filter) =>
    all.where((e) => matchesFilter(e, filter)).toList(growable: false);

/// Applies [filter] to library entries, preserving input order.
List<LibraryEntry> applyEntryFilter(
  List<LibraryEntry> all,
  ExerciseFilter filter,
) => all.where((e) => matchesEntry(e, filter)).toList(growable: false);
