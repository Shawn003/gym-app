/// Steps and cardio for fat loss. Pure — unit-tested.
///
/// Everyday movement (steps) usually burns more over a week than any change
/// to a lifting split, and costs almost no recovery — ideal in a deficit.
/// Calorie figures here are rough estimates for context ONLY: they are never
/// added to your food target, because the adaptive target already learns
/// your real burn from your weight trend (adding them would count them twice).
library;

import '../../../core/database/enums.dart';

/// Typical MET values (Compendium of Physical Activities), moderate effort.
const _met = {
  CardioKind.walk: 3.5,
  CardioKind.inclineWalk: 6.0,
  CardioKind.run: 9.0,
  CardioKind.cycle: 7.0,
  CardioKind.elliptical: 5.5,
  CardioKind.stairs: 8.0,
  CardioKind.rowing: 7.0,
  CardioKind.swim: 7.0,
  CardioKind.sport: 7.0,
  CardioKind.other: 5.0,
};

const _intensity = {
  CardioIntensity.easy: 0.8,
  CardioIntensity.moderate: 1.0,
  CardioIntensity.hard: 1.3,
};

/// Calories burned ABOVE resting: (MET − 1) × kg × hours.
double cardioKcal({
  required CardioKind kind,
  required CardioIntensity intensity,
  required int minutes,
  required double weightKg,
}) {
  final met = _met[kind]! * _intensity[intensity]!;
  return (met - 1) * weightKg * minutes / 60;
}

/// Net calories from walking: ≈0.5 kcal per kg of bodyweight per 1,000 steps.
double stepsKcal(int steps, double weightKg) => steps / 1000 * 0.5 * weightKg;

typedef DaySteps = ({DateTime day, int steps});

class StepsWeek {
  const StepsWeek({
    required this.today,
    required this.average7,
    required this.daysLogged,
    required this.daysHit,
    required this.target,
  });

  final int? today;

  /// Mean of the days you logged in the last 7 (null if none).
  final double? average7;
  final int daysLogged;
  final int daysHit;
  final int target;

  String reason(double? weightKg) {
    if (average7 == null) {
      return 'Aim for ~$target steps a day. Walking burns fat-loss calories '
          'without eating into recovery from lifting.';
    }
    final kcal = weightKg == null
        ? ''
        : ' At your weight, every 1,000 steps ≈ ${stepsKcal(1000, weightKg).round()} kcal.';
    return 'Average ${average7!.round()} steps on $daysLogged logged day'
        '${daysLogged == 1 ? '' : 's'} this week; goal met on $daysHit.$kcal';
  }
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

StepsWeek stepsWeek(List<DaySteps> days, int target, DateTime now) {
  final today = _day(now);
  final recent = [
    for (final d in days)
      if (!_day(d.day).isAfter(today) &&
          _day(d.day).isAfter(today.subtract(const Duration(days: 7))))
        d,
  ];
  int? todaySteps;
  for (final d in recent) {
    if (_day(d.day) == today) todaySteps = d.steps;
  }
  return StepsWeek(
    today: todaySteps,
    average7: recent.isEmpty
        ? null
        : recent.fold(0, (s, d) => s + d.steps) / recent.length,
    daysLogged: recent.length,
    daysHit: recent.where((d) => d.steps >= target).length,
    target: target,
  );
}
