import '../../../core/insights/confidence.dart';
import '../../../core/insights/regression.dart';

/// One day's weigh-in (the last one logged that day).
typedef DailyWeight = ({DateTime day, double weight});

/// Bodyweight trend. Day-to-day weight swings ±1–2 kg with water, salt and
/// food in the gut, so the app judges progress by the 7-day average and the
/// weekly rate — never a single morning. Pure — unit-tested.
class WeightTrend {
  const WeightTrend({
    required this.days,
    this.today,
    this.average7,
    this.weeklyChangeKg,
    required this.sufficiency,
  });

  /// One weight per day, oldest first.
  final List<DailyWeight> days;

  /// Today's weigh-in, if logged.
  final double? today;

  /// Mean of the weigh-ins in the last 7 days.
  final double? average7;

  /// Trend rate, kg per week (negative = losing).
  final double? weeklyChangeKg;

  /// Weigh-ins in the last 14 days → how much to trust the rate.
  final DataSufficiency sufficiency;

  /// Rate as % of bodyweight per week (negative = losing).
  double? get weeklyChangePct =>
      weeklyChangeKg == null || average7 == null || average7 == 0
      ? null
      : weeklyChangeKg! / average7! * 100;

  /// The one-line "why" for the numbers.
  String get reason {
    final n = days.where((d) => d.day.isAfter(_cutoff(days, 7))).length;
    if (average7 == null) {
      return 'Weigh in each morning (after the toilet, before food) — the '
          '7-day average is what counts, not any single day.';
    }
    final base =
        'Average of $n weigh-in${n == 1 ? '' : 's'} in the last 7 '
        'days. Daily weight swings ±1–2 kg with water and food, so the trend '
        'is what matters.';
    return sufficiency.note == null ? base : '$base ${sufficiency.note}.';
  }
}

DateTime _cutoff(List<DailyWeight> days, int n) {
  final last = days.isEmpty ? DateTime.now() : days.last.day;
  return last.subtract(Duration(days: n));
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Collapses weigh-ins to one per day (the latest that day), oldest first.
List<DailyWeight> dailyWeights(
  Iterable<({DateTime date, double weight})> entries,
) {
  final latest = <DateTime, ({DateTime at, double weight})>{};
  for (final e in entries) {
    final d = _day(e.date);
    final cur = latest[d];
    if (cur == null || !e.date.isBefore(cur.at)) {
      latest[d] = (at: e.date, weight: e.weight);
    }
  }
  final days = latest.keys.toList()..sort();
  return [for (final d in days) (day: d, weight: latest[d]!.weight)];
}

/// Computes the trend as of [now].
///
/// * 7-day average = mean of weigh-ins in the 7 days up to [now].
/// * Weekly rate = slope of a straight line fitted through the last 21 days
///   (needs ≥4 weigh-ins spanning ≥7 days) — steadier than comparing two
///   single days. Falls back to this week's average minus last week's.
WeightTrend computeWeightTrend(
  Iterable<({DateTime date, double weight})> entries,
  DateTime now,
) {
  final days = [
    for (final d in dailyWeights(entries))
      if (!d.day.isAfter(_day(now))) d,
  ];
  final today = _day(now);
  final in7 = [
    for (final d in days)
      if (d.day.isAfter(today.subtract(const Duration(days: 7)))) d.weight,
  ];
  final prev7 = [
    for (final d in days)
      if (d.day.isAfter(today.subtract(const Duration(days: 14))) &&
          !d.day.isAfter(today.subtract(const Duration(days: 7))))
        d.weight,
  ];
  double? mean(List<double> xs) =>
      xs.isEmpty ? null : xs.reduce((a, b) => a + b) / xs.length;

  final window = [
    for (final d in days)
      if (d.day.isAfter(today.subtract(const Duration(days: 21)))) d,
  ];
  double? rate;
  if (window.length >= 4 &&
      window.last.day.difference(window.first.day).inDays >= 7) {
    final fit = fitLinear([
      for (final d in window)
        (d.day.difference(window.first.day).inDays.toDouble(), d.weight),
    ]);
    if (fit != null) rate = fit.slope * 7;
  }
  if (rate == null && in7.isNotEmpty && prev7.isNotEmpty) {
    rate = mean(in7)! - mean(prev7)!;
  }

  final recent14 = days
      .where((d) => d.day.isAfter(today.subtract(const Duration(days: 14))))
      .length;
  return WeightTrend(
    days: days,
    today: days.isNotEmpty && days.last.day == today ? days.last.weight : null,
    average7: mean(in7),
    weeklyChangeKg: rate,
    sufficiency: DataSufficiency(
      have: recent14,
      needForMedium: 4,
      needForHigh: 8,
      unit: 'weigh-in',
    ),
  );
}

/// 7-day rolling average for charts: one point per weigh-in day, averaging
/// the weigh-ins in the 7 days ending that day.
List<DailyWeight> rollingAverage(List<DailyWeight> days, {int window = 7}) {
  return [
    for (final d in days)
      () {
        final xs = [
          for (final e in days)
            if (!e.day.isAfter(d.day) &&
                e.day.isAfter(d.day.subtract(Duration(days: window))))
              e.weight,
        ];
        return (day: d.day, weight: xs.reduce((a, b) => a + b) / xs.length);
      }(),
  ];
}
