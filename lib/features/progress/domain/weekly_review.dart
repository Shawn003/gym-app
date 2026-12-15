/// An honest weekly summary: what went up, what held, what stalled, how
/// consistent you were, and what to change. Covers the 7 days up to now,
/// compared with your history before that. Pure — unit-tested.
library;

import '../../../core/database/enums.dart';
import '../../../core/utils/one_rep_max.dart';
import '../../training/domain/exercise_class.dart';
import '../../training/domain/models.dart';
import '../../training/domain/progression.dart';
import '../../training/domain/weekly_sets.dart';

class LiftChange {
  const LiftChange(this.name, this.detail);
  final String name;

  /// e.g. "80 kg × 10 — new best (est. 1RM 107 kg, +2.4 kg)".
  final String detail;
}

class WeeklyReview {
  const WeeklyReview({
    required this.headline,
    required this.up,
    required this.held,
    required this.down,
    required this.adherence,
    required this.changes,
    required this.sessions,
  });

  final String headline;
  final List<LiftChange> up;
  final List<LiftChange> held;

  /// Lifts below their recent best, or stalled per the progression rules.
  final List<LiftChange> down;

  /// Plain sentences: sessions, food-log days, protein days, calories.
  final List<String> adherence;

  /// Concrete suggestions, each with its reason. Empty = keep going.
  final List<String> changes;

  final int sessions;
}

typedef DayIntake = ({
  DateTime day,
  double calories,
  double proteinG,
  bool complete,
});

WeeklyReview weeklyReview({
  required List<SessionRecord> sessions,
  required Map<int, ExerciseInfo> exercises,
  required TrainingPhase phase,
  required List<DayIntake> intake,
  required double? calorieTarget,
  required double? proteinTarget,
  required double? weeklyWeightChangePct,
  required List<MuscleVolume> volume,
  required DateTime now,
  double? avgSteps,
  int? stepsTarget,
  int cardioMinutes = 0,
  int cardioSessions = 0,
}) {
  final weekStart = now.subtract(const Duration(days: 7));
  final thisWeek = [
    for (final s in sessions)
      if (s.date.isAfter(weekStart) && !s.date.isAfter(now)) s,
  ];
  final before = [
    for (final s in sessions)
      if (!s.date.isAfter(weekStart)) s,
  ];

  // ── Lifts ──
  final up = <LiftChange>[], held = <LiftChange>[], down = <LiftChange>[];
  final changes = <String>[];
  final done = <int>{for (final s in thisWeek) ...s.exerciseIds};
  for (final id in done) {
    final info = exercises[id];
    if (info == null) continue;
    final best = _bestSet(thisWeek, id);
    if (best == null) continue;
    final prior = _bestSet([
      for (final s in before)
        if (s.date.isAfter(weekStart.subtract(const Duration(days: 42)))) s,
    ], id);
    final e = _e1rm(best);
    final setText = '${fmtKg(best.weight)} kg × ${best.reps}';
    if (prior == null) {
      held.add(LiftChange(info.name, '$setText — first time in 6 weeks'));
      continue;
    }
    final pe = _e1rm(prior);
    final trend = liftTrend(workingHistory(sessions, id), phase);
    if (e > pe * 1.005) {
      up.add(
        LiftChange(
          info.name,
          '$setText — est. 1RM ${e.toStringAsFixed(0)} kg, up ${fmtKg(e - pe)} kg',
        ),
      );
    } else if (e < pe * 0.97 || trend == LiftTrend.stalled) {
      down.add(
        LiftChange(
          info.name,
          '$setText vs ${fmtKg(prior.weight)} kg × ${prior.reps} recently'
          '${trend == LiftTrend.stalled ? ' — stalled 3 sessions' : ''}',
        ),
      );
      if (trend == LiftTrend.stalled) {
        changes.add(
          '${info.name}: no progress for 3 sessions — take ~10% '
          'off and build back up, or swap it (the workout screen suggests '
          'similar exercises).',
        );
      }
    } else {
      held.add(
        LiftChange(
          info.name,
          '$setText — ${phase == TrainingPhase.fatLoss ? 'held in a cut ✓' : 'same as recently'}',
        ),
      );
    }
  }
  int byName(LiftChange a, LiftChange b) => a.name.compareTo(b.name);
  up.sort(byName);
  held.sort(byName);
  down.sort(byName);

  // ── Adherence ──
  final adherence = <String>[];
  final prev4 = [
    for (final s in before)
      if (s.date.isAfter(weekStart.subtract(const Duration(days: 28)))) s,
  ];
  final usual = prev4.length / 4;
  adherence.add(
    '${thisWeek.length} workout${thisWeek.length == 1 ? '' : 's'} '
    'in the last 7 days (your usual: ${usual.toStringAsFixed(1)}/week).',
  );

  final week = [
    for (final d in intake)
      if (d.day.isAfter(weekStart.subtract(const Duration(days: 1))) &&
          !d.day.isAfter(now))
        d,
  ];
  final logged = week.where((d) => d.calories > 0).toList();
  final complete = logged.where((d) => d.complete).toList();
  adherence.add(
    'Food logged on ${logged.length} of 7 days'
    '${complete.length < logged.length ? ' (${logged.length - complete.length} with foods missing calories)' : ''}.',
  );
  if (proteinTarget != null && logged.isNotEmpty) {
    final hit = logged.where((d) => d.proteinG >= proteinTarget * 0.9).length;
    adherence.add(
      'Protein target (${proteinTarget.round()} g) hit on $hit of '
      '${logged.length} logged days.',
    );
    if (logged.length >= 3 && hit * 2 < logged.length) {
      changes.add(
        'Protein: under target on most days. In a deficit, protein '
        'is what keeps the weight you lose from being muscle — add a '
        'protein source to two meals.',
      );
    }
  }
  if (calorieTarget != null && complete.isNotEmpty) {
    final avg = complete.fold(0.0, (s, d) => s + d.calories) / complete.length;
    adherence.add(
      'Average ${avg.round()} kcal on fully-logged days vs a '
      '${calorieTarget.round()} target '
      '(${avg <= calorieTarget ? '${(calorieTarget - avg).round()} under' : '${(avg - calorieTarget).round()} over'}).',
    );
  }
  if (logged.length < 5) {
    changes.add(
      'Log food on at least 5–6 days a week — the calorie target '
      'learns your real maintenance from complete logs.',
    );
  }

  // ── Steps + cardio ──
  if (avgSteps != null && stepsTarget != null) {
    adherence.add(
      'Steps: ${avgSteps.round()} a day on average (goal '
      '$stepsTarget).',
    );
    if (avgSteps < stepsTarget * 0.8) {
      changes.add(
        'Steps averaged ${avgSteps.round()} — below your '
        '$stepsTarget goal. A 20–30 min walk adds ~2,500–3,500 steps and '
        'burns fat-loss calories without hurting recovery.',
      );
    }
  }
  if (cardioSessions > 0) {
    adherence.add(
      'Cardio: $cardioSessions session'
      '${cardioSessions == 1 ? '' : 's'}, $cardioMinutes min.',
    );
  }

  // ── Body + volume ──
  final pct = weeklyWeightChangePct;
  if (pct != null) {
    if (pct < -1.0) {
      changes.add(
        'Weight is dropping ${pct.abs().toStringAsFixed(1)}%/week — '
        'faster than 1% risks muscle. Eat ~150–250 kcal more per day.',
      );
    } else if (pct > -0.25 && phase == TrainingPhase.fatLoss) {
      changes.add(
        'Weight trend is ${pct.toStringAsFixed(1)}%/week — slower '
        'than the 0.5% target. Make sure everything is logged; the target '
        'adjusts weekly.',
      );
    }
  }
  for (final v in volume) {
    if (!v.isFar) continue;
    changes.add(
      v.status == VolumeStatus.low
          ? '${v.muscle.label}: ${v.setsPerWeek.toStringAsFixed(1)} hard sets/'
                'week — add a few sets (aim for 10+).'
          : '${v.muscle.label}: ${v.setsPerWeek.round()} hard sets/week — '
                'more than you can recover from in a deficit; trim to ~20.',
    );
  }

  final headline = thisWeek.isEmpty
      ? 'No workouts in the last 7 days — strength fades slowly, but a cut '
            'without lifting costs muscle. Start your next session today.'
      : down.isEmpty
      ? (up.isNotEmpty
            ? '${up.length} lift${up.length == 1 ? '' : 's'} up, nothing '
                  'going backwards — strong week for a cut.'
            : 'Strength held across the board — exactly what a cut should '
                  'look like.')
      : '${up.length} up, ${held.length} held, ${down.length} need '
            'attention.';

  return WeeklyReview(
    headline: headline,
    up: up,
    held: held,
    down: down,
    adherence: adherence,
    changes: changes,
    sessions: thisWeek.length,
  );
}

SetRecord? _bestSet(List<SessionRecord> sessions, int id) {
  SetRecord? best;
  for (final s in sessions) {
    final p = s.performanceOf(id);
    if (p == null) continue;
    for (final set in p.workingSets) {
      if (set.weight <= 0) continue;
      if (best == null || _e1rm(set) > _e1rm(best)) best = set;
    }
  }
  return best;
}

double _e1rm(SetRecord s) => epleyOneRepMax(s.weight, s.reps);
