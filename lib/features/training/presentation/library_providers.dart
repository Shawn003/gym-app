import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../exercises/presentation/exercise_providers.dart';
import '../data/library_change_service.dart';
import '../domain/models.dart';
import '../domain/plan_volume.dart';
import '../domain/program_library.dart';
import 'training_providers.dart';
import '../../../core/utils/current_day.dart';

final libraryChangeServiceProvider = Provider<LibraryChangeService>((ref) {
  return LibraryChangeService(ref.watch(appDatabaseProvider));
});

/// Built-in exercises by name (library programs reference built-ins).
final exerciseByNameProvider = Provider<Map<String, ExerciseInfo>>((ref) {
  final infos = ref.watch(exerciseInfoProvider);
  final all = ref.watch(allExercisesProvider).valueOrNull ?? const [];
  return {for (final e in all.where((e) => !e.isCustom)) e.name: ?infos[e.id]};
});

/// Your usual sessions per week (last 4 weeks), for comparing volumes
/// fairly. Falls back to your rotation length when there's no history.
final usualSessionsPerWeekProvider = Provider<double>((ref) {
  ref.watch(currentDayProvider); // recompute when the date changes
  final since = DateTime.now().subtract(const Duration(days: 28));
  final n = (ref.watch(sessionRecordsProvider).valueOrNull ?? const [])
      .where((s) => s.date.isAfter(since))
      .length;
  if (n >= 2) return n / 4;
  final rotation = (ref.watch(routinePlansProvider).valueOrNull ?? const [])
      .where((r) => r.rotationIndex != null)
      .length;
  return rotation == 0 ? 4 : rotation.toDouble();
});

/// Your current rotation's weekly hard sets per muscle.
final currentVolumeProvider = Provider<WeeklyVolume>((ref) {
  return rotationWeeklySets(
    ref.watch(routinePlansProvider).valueOrNull ?? const [],
    ref.watch(exerciseInfoProvider),
    ref.watch(usualSessionsPerWeekProvider),
  );
});

final programVolumeProvider = Provider.family<WeeklyVolume, String>((ref, id) {
  final p = libraryPrograms.firstWhere((p) => p.id == id);
  return programWeeklySets(p, ref.watch(exerciseByNameProvider));
});

final programCutProvider = Provider.family<({bool ok, String reason}), String>((
  ref,
  id,
) {
  final p = libraryPrograms.firstWhere((p) => p.id == id);
  return cutFriendliness(
    ref.watch(programVolumeProvider(id)),
    p.sessionsPerWeek,
  );
});

/// The last library change that can be undone (null = none).
final undoableLibraryChangeProvider =
    StreamProvider<({int id, String description})?>((ref) {
      return ref.watch(libraryChangeServiceProvider).watchUndoable();
    });

class LibraryFilter {
  const LibraryFilter({
    this.split,
    this.days,
    this.goal,
    this.level,
    this.cutFriendlyOnly = false,
  });
  final String? split;
  final int? days;
  final ProgramGoal? goal;
  final ProgramLevel? level;
  final bool cutFriendlyOnly;

  bool get isActive =>
      split != null ||
      days != null ||
      goal != null ||
      level != null ||
      cutFriendlyOnly;
}

class LibraryFilterController extends Notifier<LibraryFilter> {
  @override
  LibraryFilter build() => const LibraryFilter();

  void set(LibraryFilter f) => state = f;
  void clear() => state = const LibraryFilter();
}

final libraryFilterProvider =
    NotifierProvider<LibraryFilterController, LibraryFilter>(
      LibraryFilterController.new,
    );

final filteredProgramsProvider = Provider<List<LibraryProgram>>((ref) {
  final f = ref.watch(libraryFilterProvider);
  return [
    for (final p in libraryPrograms)
      if ((f.split == null || p.splitLabel == f.split) &&
          (f.days == null || p.sessionsPerWeek == f.days) &&
          (f.goal == null || p.goal == f.goal) &&
          (f.level == null || p.level == f.level) &&
          (!f.cutFriendlyOnly || ref.watch(programCutProvider(p.id)).ok))
        p,
  ];
});
