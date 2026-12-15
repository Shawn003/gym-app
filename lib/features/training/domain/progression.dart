import '../../../core/database/enums.dart';
import '../../../core/utils/one_rep_max.dart';
import 'exercise_class.dart';
import 'models.dart';

/// Double progression with stall handling. Pure — unit-tested against the
/// user's real history.
///
/// * Hit the TOP of the rep range on every working set last time → add the
///   smallest increment for this exercise type, reset to the bottom of the
///   range.
/// * Otherwise → same weight, +1 rep on the weakest set.
/// * No progress for 3 sessions → deload ~10% (or swap the exercise).
///   In a fat-loss phase a FLAT estimated 1RM is "maintained ✓", not a
///   stall; only a real drop counts.

enum TargetKind {
  /// Never done before — the user picks a starting weight.
  firstTime,

  /// Hit the top of the range: add weight.
  increase,

  /// Same weight, beat last time by a rep.
  addRep,

  /// Stalled: back off ~10% and rebuild.
  deload,
}

/// How the lift has been trending over recent sessions.
enum LiftTrend {
  /// Fewer than 4 sessions — too early to judge.
  tooEarly,

  /// A new best within the last 3 sessions.
  progressing,

  /// Flat for 3 sessions during a cut — strength kept, which is the goal.
  maintained,

  /// No progress for 3 sessions (or getting worse) — needs a change.
  stalled,

  /// Was stalled, but you already lowered the weight — building back up.
  rebuilding,
}

class SetTarget {
  const SetTarget(this.weight, this.reps);

  /// Null when there's no history (the user picks).
  final double? weight;
  final int reps;
}

class ExerciseTarget {
  const ExerciseTarget({
    required this.exerciseId,
    required this.kind,
    required this.trend,
    required this.sets,
    required this.repMin,
    required this.repMax,
    required this.restSec,
    required this.reason,
    this.lastTime,
    this.trendNote,
  });

  final int exerciseId;
  final TargetKind kind;
  final LiftTrend trend;

  /// One entry per planned working set.
  final List<SetTarget> sets;
  final int repMin;
  final int repMax;
  final int restSec;

  /// The one-line "why", e.g. "82.5 kg × 8 — you did 80 kg × 10,10,10 last
  /// time (top of 8–10), so +2.5 kg".
  final String reason;

  /// e.g. "80 kg × 10, 10, 9" — what you did last session.
  final String? lastTime;

  /// Extra context on the trend ("Holding strength in a cut ✓", stall
  /// details). Null when there's nothing to add.
  final String? trendNote;

  double? get weight => sets.isEmpty ? null : sets.first.weight;

  /// Compact headline, e.g. "82.5 kg × 8" or "80 kg × 10, 9, 9".
  String get headline {
    if (sets.isEmpty) return '';
    final w = weight;
    final reps = sets.map((s) => s.reps).toSet().length == 1
        ? '${sets.length} × ${sets.first.reps}'
        : sets.map((s) => s.reps).join(', ');
    if (w == null) return '${sets.length} × $repMin–$repMax';
    return '${fmtKg(w)} kg × $reps';
  }
}

/// Sessions (newest first) in which [exerciseId] has at least one working set.
List<({DateTime date, List<SetRecord> sets})> workingHistory(
  List<SessionRecord> sessions,
  int exerciseId,
) {
  final out = <({DateTime date, List<SetRecord> sets})>[];
  for (final s in sessions) {
    final perf = s.performanceOf(exerciseId);
    if (perf == null) continue;
    final working = perf.workingSets;
    if (working.isEmpty) continue;
    out.add((date: s.date, sets: working));
  }
  out.sort((a, b) => b.date.compareTo(a.date));
  return out;
}

double _bestE1rm(List<SetRecord> sets) => sets.fold(0, (best, s) {
  final e = s.weight > 0 ? epleyOneRepMax(s.weight, s.reps) : s.reps.toDouble();
  return e > best ? e : best;
});

/// Judges the trend over the last 4 sessions (newest first), using each
/// session's best estimated 1RM.
///
/// * progressing — one of the last 3 sessions beat the session before them.
/// * stalled — no new best for 3 sessions AND it's getting worse lately
///   (fatigue), or — outside a fat-loss phase — simply flat for 3 sessions.
/// * maintained — flat for 3 sessions during a cut: strength kept, which is
///   the goal. If you're well below your all-time best, the note says so.
({LiftTrend trend, String? note}) assessTrend(
  List<({DateTime date, List<SetRecord> sets})> history,
  TrainingPhase phase,
) {
  if (history.length < 4) return (trend: LiftTrend.tooEarly, note: null);
  final perf = [for (final h in history) _bestE1rm(h.sets)];
  final recent = perf.take(3).toList();
  final recentBest = recent.reduce((a, b) => a > b ? a : b);
  if (recentBest > perf[3] * 1.005) {
    return (trend: LiftTrend.progressing, note: null);
  }

  final gettingWorse = perf[0] < perf[2] * 0.98;
  if (gettingWorse) {
    return (
      trend: LiftTrend.stalled,
      note:
          'Est. 1RM fell over your last 3 sessions '
          '(${perf[2].round()} → ${perf[0].round()} kg) — a sign of fatigue.',
    );
  }
  if (phase != TrainingPhase.fatLoss) {
    return (
      trend: LiftTrend.stalled,
      note: 'No new best in your last 3 sessions.',
    );
  }

  // Flat during a cut: that's a win. Be honest if it's well below the best.
  var bestIdx = 0;
  for (var k = 1; k < perf.length; k++) {
    if (perf[k] > perf[bestIdx]) bestIdx = k;
  }
  final drop = 1 - perf[0] / perf[bestIdx];
  final best = history[bestIdx];
  final bestSet = best.sets.reduce(
    (a, b) =>
        epleyOneRepMax(a.weight, a.reps) >= epleyOneRepMax(b.weight, b.reps)
        ? a
        : b,
  );
  return (
    trend: LiftTrend.maintained,
    note: drop > 0.05
        ? 'Holding steady in a cut ✓ — though ${(drop * 100).round()}% below '
              'your best (${fmtKg(bestSet.weight)} kg × ${bestSet.reps} on '
              '${_shortDate(best.date)}). Add reps to rebuild.'
        : 'Holding strength in a cut ✓ — that\'s the goal while losing fat.',
  );
}

String _shortDate(DateTime d) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${d.day} ${months[d.month - 1]}';
}

/// [assessTrend] plus the "already backed off" rule: if the last session's
/// top weight is ≥5% below the one before, you've effectively deloaded, so a
/// stall reads as [LiftTrend.rebuilding] (build reps back up), not "deload
/// again". The single source of truth for the trend shown anywhere.
LiftTrend liftTrend(
  List<({DateTime date, List<SetRecord> sets})> history,
  TrainingPhase phase,
) {
  final t = assessTrend(history, phase).trend;
  if (t != LiftTrend.stalled || history.length < 2) return t;
  double top(List<SetRecord> s) =>
      s.map((x) => x.weight).reduce((a, b) => a > b ? a : b);
  return top(history[0].sets) < top(history[1].sets) * 0.95
      ? LiftTrend.rebuilding
      : t;
}

/// The recommended target for one exercise next session.
ExerciseTarget targetFor({
  required ExerciseInfo exercise,
  required RoutineItemPlan plan,
  required List<SessionRecord> history,
  required ProgressionSettings settings,
}) {
  final past = workingHistory(history, exercise.id);
  final repMin = plan.repMin;
  final repMax = plan.repMax < plan.repMin ? plan.repMin : plan.repMax;
  final setCount = plan.targetSets < 1 ? 1 : plan.targetSets;

  ExerciseTarget build(
    TargetKind kind,
    LiftTrend trend,
    List<SetTarget> sets,
    String reason, {
    String? lastTime,
    String? note,
  }) => ExerciseTarget(
    exerciseId: exercise.id,
    kind: kind,
    trend: trend,
    sets: sets,
    repMin: repMin,
    repMax: repMax,
    restSec: plan.restSec,
    reason: reason,
    lastTime: lastTime,
    trendNote: note,
  );

  if (past.isEmpty) {
    return build(
      TargetKind.firstTime,
      LiftTrend.tooEarly,
      List.filled(setCount, SetTarget(null, repMin)),
      'First time: pick a weight you could lift about ${repMax + 2} times, '
      'then do $setCount sets of $repMin–$repMax.',
    );
  }

  final last = past.first.sets;
  final topWeight = last.map((s) => s.weight).reduce((a, b) => a > b ? a : b);
  final topSets = [
    for (final s in last)
      if (s.weight == topWeight) s,
  ];
  final lastReps = [for (final s in topSets) s.reps];
  final lastTime = '${fmtKg(topWeight)} kg × ${lastReps.join(', ')}';
  final inc = incrementFor(exercise, settings, override: plan.incrementKg);
  final judged = assessTrend(past, settings.phase);

  // ── Stalled → deload ~10% ──
  // Only if you're still working at that weight: if you already dropped the
  // weight last session, you've effectively deloaded — build back up instead.
  final previousTop = past.length > 1
      ? past[1].sets.map((s) => s.weight).reduce((a, b) => a > b ? a : b)
      : topWeight;
  final alreadyBackedOff = topWeight < previousTop * 0.95;
  if (judged.trend == LiftTrend.stalled && topWeight > 0 && !alreadyBackedOff) {
    var deload = roundTo(topWeight * 0.9, inc);
    if (deload >= topWeight) deload = topWeight - inc;
    if (deload < 0) deload = 0;
    final reps = lastReps.reduce((a, b) => a > b ? a : b).clamp(repMin, repMax);
    return build(
      TargetKind.deload,
      LiftTrend.stalled,
      List.filled(setCount, SetTarget(deload, reps)),
      '${fmtKg(deload)} kg × $reps — ${judged.note} Deload ~10% from '
      '${fmtKg(topWeight)} kg and build back up, or swap to a similar exercise.',
      lastTime: lastTime,
      note: judged.note,
    );
  }
  final rebuilding = alreadyBackedOff && judged.trend == LiftTrend.stalled;
  final trend = rebuilding ? LiftTrend.rebuilding : judged.trend;
  final trendNote = rebuilding
      ? 'You already lowered the weight last time — build reps back up from '
            'here.'
      : judged.note;

  // ── Top of the range on every working set → add weight ──
  final hitTop =
      topSets.length >= setCount && lastReps.every((r) => r >= repMax);
  if (hitTop) {
    final next = topWeight + inc;
    return build(
      TargetKind.increase,
      trend,
      List.filled(setCount, SetTarget(next, repMin)),
      '${fmtKg(next)} kg × $repMin — you did $lastTime last time (top of '
      '$repMin–$repMax), so +${fmtKg(inc)} kg (${incrementRuleLabel(exercise)} '
      'step).',
      lastTime: lastTime,
      note: trendNote,
    );
  }

  // ── Otherwise: same weight, +1 rep on the weakest set ──
  final base = [
    for (var i = 0; i < setCount; i++)
      i < lastReps.length ? lastReps[i] : lastReps.last,
  ];
  var weakest = 0;
  for (var i = 1; i < base.length; i++) {
    if (base[i] < base[weakest]) weakest = i;
  }
  final targets = [...base];
  if (targets[weakest] < repMax) targets[weakest] += 1;
  final sameWeightReason = topWeight == 0
      ? 'Bodyweight × ${targets.join(', ')} — last time ${lastReps.join(', ')}; '
            'add a rep to your weakest set. At $repMax on every set, add weight.'
      : '${fmtKg(topWeight)} kg × ${targets.join(', ')} — last time '
            '$lastTime; add 1 rep to your weakest set. At $repMax on every set, '
            'add weight.';
  return build(
    TargetKind.addRep,
    trend,
    [for (final r in targets) SetTarget(topWeight, r)],
    sameWeightReason,
    lastTime: lastTime,
    note: trendNote,
  );
}

/// Up to [limit] exercises that train the same main muscle — swap options
/// for a stalled lift. Prefers ones you've done before, then the same
/// compound/isolation type.
List<ExerciseInfo> swapCandidates(
  ExerciseInfo exercise,
  List<ExerciseInfo> pool, {
  Map<int, int> timesUsed = const {},
  int limit = 3,
}) {
  if (exercise.primaryMuscles.isEmpty) return const [];
  final main = exercise.primaryMuscles.first;
  final compound = isCompound(exercise);
  final options = [
    for (final e in pool)
      if (e.id != exercise.id &&
          e.primaryMuscles.isNotEmpty &&
          e.primaryMuscles.first == main)
        e,
  ];
  int score(ExerciseInfo e) =>
      (timesUsed[e.id] ?? 0) * 10 + (isCompound(e) == compound ? 5 : 0);
  options.sort((a, b) {
    final s = score(b).compareTo(score(a));
    return s != 0 ? s : a.name.compareTo(b.name);
  });
  return options.take(limit).toList();
}
