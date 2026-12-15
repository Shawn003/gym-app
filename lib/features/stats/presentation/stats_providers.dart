import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../history/presentation/history_providers.dart';
import '../data/stats_repository.dart';
import '../domain/dashboard_metrics.dart';
import '../domain/logged_set.dart';
import '../domain/personal_records.dart';
import '../../../core/utils/current_day.dart';

final statsRepositoryProvider = Provider<StatsRepository>((ref) {
  return StatsRepository(ref.watch(appDatabaseProvider));
});

/// Live count of finished workouts, straight from the DB.
final completedSessionCountProvider = StreamProvider<int>((ref) {
  return ref.watch(appDatabaseProvider).watchCompletedSessionCount();
});

final loggedSetsProvider = StreamProvider<List<LoggedSet>>((ref) {
  return ref.watch(statsRepositoryProvider).watchLoggedSets();
});

List<LoggedSet> _sets(Ref ref) =>
    ref.watch(loggedSetsProvider).valueOrNull ?? const [];

/// All derived PRs (per exercise), recomputed whenever sets change.
final exercisePrsProvider = Provider<List<ExercisePrs>>((ref) {
  return computeAllPrs(_sets(ref));
});

/// Top PRs by estimated 1RM, for the dashboard "recent PRs" card.
final topPrsProvider = Provider<List<ExercisePrs>>((ref) {
  final prs = [...ref.watch(exercisePrsProvider)]
    ..sort((a, b) => b.bestE1rm.e1rm.compareTo(a.bestE1rm.e1rm));
  return prs.take(3).toList();
});

final volumeTrendProvider = Provider<List<TrendPoint>>((ref) {
  return volumeTrend(_sets(ref));
});

/// Name + best-1RM trend for the most-logged exercise (dashboard chart).
final oneRmTrendProvider = Provider<({String name, List<TrendPoint> points})?>((
  ref,
) {
  final sets = _sets(ref);
  final id = mostLoggedExerciseId(sets);
  if (id == null) return null;
  final name = sets.firstWhere((s) => s.exerciseId == id).exerciseName;
  return (name: name, points: e1rmTrend(sets, id));
});

/// Dates of all completed sessions (drives streak / weekly count).
final sessionDatesProvider = Provider<List<DateTime>>((ref) {
  final sessions = ref.watch(completedSessionsProvider).valueOrNull ?? const [];
  return sessions.map((s) => s.startedAt).toList();
});

final weekStreakProvider = Provider<int>((ref) {
  ref.watch(currentDayProvider); // recompute when the date changes
  return weekStreak(ref.watch(sessionDatesProvider), DateTime.now());
});

final thisWeekCountProvider = Provider<int>((ref) {
  ref.watch(currentDayProvider); // recompute when the date changes
  return workoutsThisWeek(ref.watch(sessionDatesProvider), DateTime.now());
});
