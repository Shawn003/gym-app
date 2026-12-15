import '../../../core/insights/confidence.dart';
import '../../../core/insights/regression.dart';
import '../../../core/utils/one_rep_max.dart';
import '../../training/domain/models.dart';

/// Fat-loss nutrition: an ADAPTIVE calorie target learned from your own
/// weight trend and intake, a protein target from bodyweight, and warnings
/// when the deficit looks too aggressive. Pure — unit-tested.
///
/// Energy balance: 1 kg of body weight change ≈ 7,700 kcal. If over the last
/// few weeks you averaged A kcal/day and your weight trend moved S kg/day,
/// your real maintenance ≈ A − S × 7,700. That beats any formula, because it
/// is measured on you — but only once there's enough data.

const kcalPerKg = 7700.0;

/// Window used to learn maintenance.
const adaptiveWindowDays = 21;

typedef DailyIntake = ({DateTime day, double calories, bool complete});
typedef WeighIn = ({DateTime date, double weight});

class NutritionSettings {
  const NutritionSettings({this.proteinPerKg = 1.8, this.targetLossPct = 0.6});

  /// g protein per kg bodyweight (1.6–2.2 is the evidence-backed range).
  final double proteinPerKg;

  /// Target loss, % of bodyweight per week (clamped to 0.5–0.75).
  final double targetLossPct;
}

class NutritionPlan {
  const NutritionPlan({
    required this.calorieTarget,
    required this.proteinTargetG,
    required this.maintenance,
    required this.isEstimate,
    required this.calorieReason,
    required this.proteinReason,
    required this.sufficiency,
    required this.weekStart,
  });

  final double calorieTarget;
  final double proteinTargetG;

  /// Learned (or estimated) maintenance calories.
  final double maintenance;

  /// True = formula estimate; false = learned from your data.
  final bool isEstimate;

  final String calorieReason;
  final String proteinReason;

  /// Logged-food days in the window — how much the learned value is trusted.
  final DataSufficiency sufficiency;

  /// The plan is recalculated weekly, from data up to this Monday.
  final DateTime weekStart;
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime mondayOf(DateTime d) =>
    _day(d).subtract(Duration(days: d.weekday - DateTime.monday));

/// Learns maintenance from the [adaptiveWindowDays] before [asOf], or null if
/// there isn't enough data: needs ≥14 days spanned, ≥10 days with complete
/// food logs, ≥8 weigh-ins. Also null if the result is implausible (usually a
/// sign that food isn't being fully logged).
({
  double maintenance,
  double avgIntake,
  double slopeKgPerWeek,
  int loggedDays,
  int weighIns,
})?
learnMaintenance({
  required List<DailyIntake> intake,
  required List<WeighIn> weights,
  required DateTime asOf,
  double? bmr,
}) {
  final end = _day(asOf);
  final start = end.subtract(const Duration(days: adaptiveWindowDays));
  bool inWindow(DateTime d) => !d.isBefore(start) && d.isBefore(end);

  final logged = [
    for (final i in intake)
      if (inWindow(i.day) && i.complete && i.calories > 0) i,
  ];
  final byDay = <DateTime, double>{};
  for (final w in weights) {
    if (inWindow(w.date)) byDay[_day(w.date)] = w.weight;
  }
  if (logged.length < 10 || byDay.length < 8) return null;
  final days = byDay.keys.toList()..sort();
  if (days.last.difference(days.first).inDays < 14) return null;

  final fit = fitLinear([
    for (final d in days)
      (d.difference(days.first).inDays.toDouble(), byDay[d]!),
  ]);
  if (fit == null) return null;
  final avgIntake = logged.fold(0.0, (s, i) => s + i.calories) / logged.length;
  final maintenance = avgIntake - fit.slope * kcalPerKg;

  // Sanity: real maintenance is ~1.1–2.6 × BMR. Outside that, the inputs are
  // off (most often: not every food logged), so don't trust it.
  if (bmr != null && (maintenance < bmr * 1.1 || maintenance > bmr * 2.6)) {
    return null;
  }
  return (
    maintenance: maintenance,
    avgIntake: avgIntake,
    slopeKgPerWeek: fit.slope * 7,
    loggedDays: logged.length,
    weighIns: byDay.length,
  );
}

/// This week's calorie and protein targets.
///
/// [estimatedMaintenance] / [bmr] come from Mifflin-St Jeor × activity (null
/// if the profile is incomplete). [trendWeight] is the 7-day average.
NutritionPlan? planNutrition({
  required List<DailyIntake> intake,
  required List<WeighIn> weights,
  required double? trendWeight,
  required double? estimatedMaintenance,
  required double? bmr,
  required NutritionSettings settings,
  required DateTime now,
  String estimateBasis = 'Mifflin-St Jeor × activity',
}) {
  if (trendWeight == null) return null;
  final weekStart = mondayOf(now);
  final learned = learnMaintenance(
    intake: intake,
    weights: weights,
    asOf: weekStart,
    bmr: bmr,
  );

  final loggedDays = [
    for (final i in intake)
      if (!i.day.isBefore(
            weekStart.subtract(const Duration(days: adaptiveWindowDays)),
          ) &&
          i.day.isBefore(weekStart) &&
          i.complete &&
          i.calories > 0)
        i,
  ].length;
  final sufficiency = DataSufficiency(
    have: loggedDays,
    needForMedium: 10,
    needForHigh: 18,
    unit: 'day of full food logs',
  );

  final double maintenance;
  final String maintenanceWhy;
  if (learned != null) {
    maintenance = learned.maintenance;
    final dir = learned.slopeKgPerWeek <= 0 ? 'lost' : 'gained';
    maintenanceWhy =
        'You averaged ${learned.avgIntake.round()} kcal/day while your trend '
        '$dir ${learned.slopeKgPerWeek.abs().toStringAsFixed(2)} kg/week '
        '(${learned.loggedDays} logged days, ${learned.weighIns} weigh-ins) '
        '→ maintenance ≈ ${maintenance.round()} kcal.';
  } else if (estimatedMaintenance != null) {
    maintenance = estimatedMaintenance;
    maintenanceWhy =
        'Estimate: maintenance ≈ ${maintenance.round()} kcal '
        '($estimateBasis). It becomes your measured maintenance after ~2–3 '
        'weeks of weigh-ins and complete food logs.';
  } else {
    return null;
  }

  final pct = settings.targetLossPct.clamp(0.5, 0.75);
  final lossPerWeek = trendWeight * pct / 100;
  final deficit = lossPerWeek * kcalPerKg / 7;
  final floor = bmr == null ? 1200.0 : (bmr < 1200 ? 1200.0 : bmr);
  var target = maintenance - deficit;
  final floored = target < floor;
  if (floored) target = floor;

  final calorieReason =
      '$maintenanceWhy Target = maintenance − '
      '${deficit.round()} kcal to lose ~${lossPerWeek.toStringAsFixed(2)} '
      'kg/week (${pct.toStringAsFixed(2)}% of ${trendWeight.toStringAsFixed(1)} '
      'kg)${floored ? ', raised to your BMR — never eat below it' : ''}. '
      'Updated weekly.';
  final protein = trendWeight * settings.proteinPerKg;
  return NutritionPlan(
    calorieTarget: target,
    proteinTargetG: protein,
    maintenance: maintenance,
    isEstimate: learned == null,
    calorieReason: calorieReason,
    proteinReason:
        '${settings.proteinPerKg.toStringAsFixed(1)} g × '
        '${trendWeight.toStringAsFixed(1)} kg (your 7-day average) — the '
        'amount that protects muscle in a deficit.',
    sufficiency: sufficiency,
    weekStart: weekStart,
  );
}

// ── Warnings: is the deficit too aggressive? ───────────────────────────────

class CutWarning {
  const CutWarning(this.title, this.reason);
  final String title;
  final String reason;
}

/// Losing faster than 1% of bodyweight per week (2-week+ trend).
CutWarning? tooFastWarning({required double? weeklyChangePct}) {
  if (weeklyChangePct == null || weeklyChangePct >= -1.0) return null;
  return CutWarning(
    'Losing too fast',
    'Your trend is ${weeklyChangePct.toStringAsFixed(1)}% of bodyweight per '
        'week — above 1%, more of it tends to be muscle. Eat ~150–250 kcal '
        'more per day.',
  );
}

/// Two or more of your main lifts got weaker two weeks in a row — a classic
/// sign the deficit is too deep (or recovery too poor).
CutWarning? liftsDroppingWarning({
  required List<SessionRecord> sessions,
  required Map<int, String> names,
  required DateTime now,
  int mainLifts = 5,
}) {
  final since = mondayOf(now).subtract(const Duration(days: 7 * 6));
  final recent = [
    for (final s in sessions)
      if (!s.date.isBefore(since)) s,
  ];
  // Main lifts = most working sets in the last 6 weeks.
  final setCount = <int, int>{};
  for (final s in recent) {
    for (final e in s.exercises) {
      setCount[e.exerciseId] =
          (setCount[e.exerciseId] ?? 0) + e.workingSets.length;
    }
  }
  final main =
      (setCount.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
          .take(mainLifts)
          .map((e) => e.key);

  final dropping = <String>[];
  for (final id in main) {
    // Best estimated 1RM per week (Monday-start).
    final weekly = <DateTime, double>{};
    for (final s in recent) {
      final p = s.performanceOf(id);
      if (p == null) continue;
      for (final set in p.workingSets) {
        final e = set.weight > 0 ? epleyOneRepMax(set.weight, set.reps) : 0.0;
        final w = mondayOf(s.date);
        if (e > (weekly[w] ?? 0)) weekly[w] = e;
      }
    }
    final weeks = weekly.keys.toList()..sort();
    if (weeks.length < 3) continue;
    final last3 = weeks.sublist(weeks.length - 3);
    // Must be three consecutive weeks.
    if (last3[2].difference(last3[0]).inDays != 14) continue;
    final a = weekly[last3[0]]!, b = weekly[last3[1]]!, c = weekly[last3[2]]!;
    if (b < a * 0.99 && c < b * 0.99) dropping.add(names[id] ?? 'a lift');
  }
  if (dropping.length < 2) return null;
  return CutWarning(
    'Lifts dropping',
    '${dropping.join(', ')} got weaker two weeks in a row. In a cut, '
        'strength should hold — try ~150–250 kcal more per day and check '
        'your sleep.',
  );
}
