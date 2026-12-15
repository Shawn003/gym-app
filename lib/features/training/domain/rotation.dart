import 'dart:math' show sqrt;

import 'package:intl/intl.dart';

import 'models.dart';
import 'weekly_sets.dart';

/// Which routine is next. Pure — unit-tested.
///
/// Routines with a rotationIndex form the cycle (e.g. Push → Pull → Legs).
/// The next session is the one AFTER your last completed one, regardless of
/// how many days have passed. Old workouts logged before routines existed are
/// matched to a routine by exercise overlap.

/// The routine a finished session belongs to, or null if it doesn't match.
///
/// 1. Started from a routine in the rotation → that routine.
/// 2. Shares at least half its exercises with a routine → the best overlap.
/// 3. Otherwise, by WHAT IT TRAINED: the routine whose muscle profile is most
///    similar (back + biceps → Pull, even with different exercises). This is
///    what keeps the rotation right after switching programs or freestyling.
RoutinePlan? routineOf(
  SessionRecord session,
  List<RoutinePlan> rotation, {
  Map<int, ExerciseInfo> exercises = const {},
}) {
  if (session.templateId != null) {
    for (final r in rotation) {
      if (r.id == session.templateId) return r;
    }
  }
  final ids = session.exerciseIds;
  if (ids.isEmpty) return null;
  RoutinePlan? best;
  var bestOverlap = 0;
  for (final r in rotation) {
    final overlap = ids.intersection(r.exerciseIds).length;
    if (overlap > bestOverlap) {
      best = r;
      bestOverlap = overlap;
    }
  }
  if (bestOverlap * 2 >= ids.length) return best;

  // By muscle profile.
  if (exercises.isEmpty) return null;
  final sessionProfile = <TrainingMuscle, double>{};
  for (final p in session.exercises) {
    _addMuscles(
      sessionProfile,
      exercises[p.exerciseId],
      p.workingSets.isEmpty ? 1 : p.workingSets.length.toDouble(),
    );
  }
  RoutinePlan? closest;
  var bestSim = 0.0;
  for (final r in rotation) {
    final profile = <TrainingMuscle, double>{};
    for (final i in r.items) {
      _addMuscles(profile, exercises[i.exerciseId], i.targetSets.toDouble());
    }
    final sim = _cosine(sessionProfile, profile);
    if (sim > bestSim) {
      bestSim = sim;
      closest = r;
    }
  }
  return bestSim >= 0.6 ? closest : null;
}

void _addMuscles(
  Map<TrainingMuscle, double> into,
  ExerciseInfo? e,
  double weight,
) {
  if (e == null) return;
  for (final m in e.primaryMuscles) {
    final t = trainingMuscleOf(m);
    if (t != null) into[t] = (into[t] ?? 0) + weight;
  }
}

double _cosine(Map<TrainingMuscle, double> a, Map<TrainingMuscle, double> b) {
  var dot = 0.0, na = 0.0, nb = 0.0;
  for (final m in TrainingMuscle.values) {
    final x = a[m] ?? 0, y = b[m] ?? 0;
    dot += x * y;
    na += x * x;
    nb += y * y;
  }
  return na == 0 || nb == 0 ? 0 : dot / (sqrt(na) * sqrt(nb));
}

class NextWorkout {
  const NextWorkout({
    required this.routine,
    required this.reason,
    this.lastRoutine,
    this.lastDate,
    this.restDay = false,
    this.restReason,
  });

  /// Null only when there's no rotation set up.
  final RoutinePlan? routine;

  /// e.g. "Last workout was Pull on Tue 30 Sep → Legs is next".
  final String reason;

  final RoutinePlan? lastRoutine;
  final DateTime? lastDate;

  /// True when today should be a rest day (the user can still train).
  final bool restDay;
  final String? restReason;
}

/// Routines in rotation order.
List<RoutinePlan> rotationOf(List<RoutinePlan> routines) {
  final list = [
    for (final r in routines)
      if (r.rotationIndex != null) r,
  ]..sort((a, b) => a.rotationIndex!.compareTo(b.rotationIndex!));
  return list;
}

/// Decides today's workout from [completed] sessions (any order).
NextWorkout nextWorkout({
  required List<SessionRecord> completed,
  required List<RoutinePlan> routines,
  required DateTime now,
  Map<int, ExerciseInfo> exercises = const {},
}) {
  final rotation = rotationOf(routines);
  if (rotation.isEmpty) {
    return const NextWorkout(
      routine: null,
      reason: 'Set up your routines and their order to get a daily plan.',
    );
  }

  final sorted = [...completed]..sort((a, b) => b.date.compareTo(a.date));
  final rest = _restDay(sorted, now);

  for (final s in sorted) {
    final r = routineOf(s, rotation, exercises: exercises);
    if (r == null) continue;
    final next = rotation[(rotation.indexOf(r) + 1) % rotation.length];
    final when = _dayLabel(s.date, now);
    return NextWorkout(
      routine: next,
      lastRoutine: r,
      lastDate: s.date,
      reason: 'Last workout was ${r.name} $when → ${next.name} is next.',
      restDay: rest != null,
      restReason: rest,
    );
  }
  return NextWorkout(
    routine: rotation.first,
    reason:
        'Start of your rotation: ${rotation.map((r) => r.name).join(' → ')}.',
    restDay: rest != null,
    restReason: rest,
  );
}

/// A reason to rest today, or null. Rest if you already trained today, or
/// trained 3 days in a row (yesterday and the two days before).
String? _restDay(List<SessionRecord> newestFirst, DateTime now) {
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  final today = day(now);
  final days = {for (final s in newestFirst) day(s.date)};
  if (days.contains(today)) {
    return 'You already trained today. Recovery is when you get stronger — '
        'rest, eat your protein, sleep.';
  }
  final streak = [
    1,
    2,
    3,
  ].every((n) => days.contains(today.subtract(Duration(days: n))));
  if (streak) {
    return 'You trained 3 days in a row. A rest day now keeps strength up '
        'while you\'re in a deficit.';
  }
  return null;
}

String _dayLabel(DateTime date, DateTime now) {
  final d = DateTime(date.year, date.month, date.day);
  final t = DateTime(now.year, now.month, now.day);
  final diff = t.difference(d).inDays;
  if (diff == 0) return 'today';
  if (diff == 1) return 'yesterday';
  if (diff < 7) return 'on ${DateFormat.EEEE().format(date)}';
  return 'on ${DateFormat('EEE d MMM').format(date)}';
}
