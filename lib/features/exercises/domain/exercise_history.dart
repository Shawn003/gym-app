import '../../../core/utils/one_rep_max.dart';
import '../../stats/domain/logged_set.dart';

/// One past session of a single exercise: its sets in order.
class ExerciseSession {
  const ExerciseSession({required this.date, required this.sets});

  final DateTime date;
  final List<LoggedSet> sets;

  List<LoggedSet> get workingSets => [
    for (final s in sets)
      if (!s.isWarmup && s.weight > 0 && s.reps > 0) s,
  ];

  /// Best working set by estimated 1RM, or null if only warm-ups.
  LoggedSet? get bestSet {
    LoggedSet? best;
    for (final s in workingSets) {
      if (best == null ||
          epleyOneRepMax(s.weight, s.reps) >
              epleyOneRepMax(best.weight, best.reps)) {
        best = s;
      }
    }
    return best;
  }
}

/// The user's sessions of [exerciseId], newest first (at most [limit]).
/// Pure — built from the flat completed-set list.
List<ExerciseSession> recentSessionsFor(
  List<LoggedSet> sets,
  int exerciseId, {
  int limit = 5,
}) {
  final bySession = <int, List<LoggedSet>>{};
  for (final s in sets) {
    if (s.exerciseId == exerciseId) {
      bySession.putIfAbsent(s.sessionId, () => []).add(s);
    }
  }
  final sessions = [
    for (final list in bySession.values)
      ExerciseSession(
        date: list.first.date,
        sets: [...list]..sort((a, b) => a.setNumber.compareTo(b.setNumber)),
      ),
  ]..sort((a, b) => b.date.compareTo(a.date));
  return sessions.take(limit).toList();
}

/// Best working set ever for [exerciseId] by estimated 1RM, or null.
LoggedSet? bestSetEver(List<LoggedSet> sets, int exerciseId) {
  LoggedSet? best;
  for (final s in sets) {
    if (s.exerciseId != exerciseId || s.isWarmup) continue;
    if (s.weight <= 0 || s.reps <= 0) continue;
    if (best == null ||
        epleyOneRepMax(s.weight, s.reps) >
            epleyOneRepMax(best.weight, best.reps)) {
      best = s;
    }
  }
  return best;
}
