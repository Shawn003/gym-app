import '../../../core/database/enums.dart';
import '../../stats/domain/dashboard_metrics.dart' show TrendPoint, weekStart;
import '../../stats/domain/logged_set.dart';

/// Leg-dominant muscle groups (for the upper:lower split).
const Set<Muscle> lowerBodyMuscles = {
  Muscle.quads,
  Muscle.hamstrings,
  Muscle.glutes,
  Muscle.calves,
  Muscle.adductors,
  Muscle.abductors,
};

const Set<MovementPattern> pushPatterns = {
  MovementPattern.horizontalPush,
  MovementPattern.verticalPush,
};

const Set<MovementPattern> pullPatterns = {
  MovementPattern.horizontalPull,
  MovementPattern.verticalPull,
};

/// Total working volume per ISO week (Monday-keyed), chronological.
List<TrendPoint> weeklyVolume(List<LoggedSet> sets) {
  final byWeek = <DateTime, double>{};
  for (final s in sets) {
    if (s.isWarmup) continue;
    final w = weekStart(s.date);
    byWeek[w] = (byWeek[w] ?? 0) + s.volume;
  }
  return _sortedPoints(byWeek);
}

/// Number of distinct workout days per week — a consistency signal.
List<TrendPoint> workoutsPerWeek(List<DateTime> sessionDates) {
  final byWeek = <DateTime, double>{};
  for (final d in sessionDates) {
    final w = weekStart(d);
    byWeek[w] = (byWeek[w] ?? 0) + 1;
  }
  return _sortedPoints(byWeek);
}

List<TrendPoint> _sortedPoints(Map<DateTime, double> byWeek) =>
    byWeek.entries.map((e) => TrendPoint(e.key, e.value)).toList()
      ..sort((a, b) => a.date.compareTo(b.date));

/// Working volume attributed to each primary muscle (a set counts fully toward
/// each of its primary muscles).
Map<Muscle, double> muscleGroupVolume(List<LoggedSet> sets) {
  final result = <Muscle, double>{};
  for (final s in sets) {
    if (s.isWarmup) continue;
    for (final m in s.primaryMuscles) {
      result[m] = (result[m] ?? 0) + s.volume;
    }
  }
  return result;
}

/// Muscle groups ranked by volume (highest first).
List<MapEntry<Muscle, double>> musclesByVolume(
  List<LoggedSet> sets, {
  int? limit,
}) {
  final entries = muscleGroupVolume(sets).entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return limit == null ? entries : entries.take(limit).toList();
}

/// Push/pull and upper/lower working-volume split.
class MuscleBalance {
  const MuscleBalance({
    required this.pushVolume,
    required this.pullVolume,
    required this.upperVolume,
    required this.lowerVolume,
  });

  final double pushVolume;
  final double pullVolume;
  final double upperVolume;
  final double lowerVolume;

  bool get hasPushPull => pushVolume + pullVolume > 0;
  bool get hasUpperLower => upperVolume + lowerVolume > 0;

  /// Fraction of push+pull that is push (0..1).
  double get pushShare =>
      hasPushPull ? pushVolume / (pushVolume + pullVolume) : 0;

  /// Fraction of upper+lower that is lower (0..1).
  double get lowerShare =>
      hasUpperLower ? lowerVolume / (upperVolume + lowerVolume) : 0;
}

MuscleBalance computeBalance(List<LoggedSet> sets) {
  var push = 0.0, pull = 0.0, upper = 0.0, lower = 0.0;
  for (final s in sets) {
    if (s.isWarmup) continue;
    final v = s.volume;
    if (pushPatterns.contains(s.movementPattern)) push += v;
    if (pullPatterns.contains(s.movementPattern)) pull += v;
    if (s.primaryMuscles.any(lowerBodyMuscles.contains)) {
      lower += v;
    } else if (s.primaryMuscles.isNotEmpty) {
      upper += v;
    }
  }
  return MuscleBalance(
    pushVolume: push,
    pullVolume: pull,
    upperVolume: upper,
    lowerVolume: lower,
  );
}

/// Human ratio like "1.5 : 1" for two magnitudes.
String ratioLabel(double a, double b) {
  if (a <= 0 && b <= 0) return '—';
  if (b <= 0) return '∞ : 1';
  if (a <= 0) return '1 : ∞';
  return a >= b
      ? '${(a / b).toStringAsFixed(1)} : 1'
      : '1 : ${(b / a).toStringAsFixed(1)}';
}
