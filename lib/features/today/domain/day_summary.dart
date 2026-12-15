/// End-of-day summary — shown once weight, workout (or rest day) and food are
/// all logged. Plain sentences with the numbers behind them. Pure.
library;

class DaySummary {
  const DaySummary(this.lines, {required this.headline});

  /// One-line verdict, e.g. "Good day: deficit hit, protein hit, Push done."
  final String headline;

  /// Each with its reason.
  final List<String> lines;
}

DaySummary summarizeDay({
  required double caloriesEaten,
  required bool caloriesComplete,
  required double? calorieTarget,
  required double proteinEaten,
  required double? proteinTarget,
  required String? workoutDone,
  required int workingSets,
  required bool restDay,
  required String? nextRoutine,
  required double? weightToday,
  required double? average7,
  int? steps,
  int? stepsTarget,
}) {
  final lines = <String>[];
  final wins = <String>[];

  if (calorieTarget != null) {
    final diff = calorieTarget - caloriesEaten;
    final eaten = '${caloriesEaten.round()}${caloriesComplete ? '' : '+'} kcal';
    if (diff >= -100) {
      wins.add('calories on target');
      lines.add(
        'Calories: $eaten of ${calorieTarget.round()} — '
        '${diff >= 0 ? '${diff.round()} under' : 'right on'} target, so the '
        'planned deficit happened.',
      );
    } else {
      lines.add(
        'Calories: $eaten — ${(-diff).round()} over target. One day '
        'doesn\'t matter; the weekly average does.',
      );
    }
    if (!caloriesComplete) {
      lines.add('Some foods had no calories, so the real total is higher.');
    }
  }
  if (proteinTarget != null) {
    if (proteinEaten >= proteinTarget * 0.9) {
      wins.add('protein hit');
      lines.add(
        'Protein: ${proteinEaten.round()} g of ${proteinTarget.round()} '
        'g — enough to protect muscle in a deficit.',
      );
    } else {
      lines.add(
        'Protein: ${proteinEaten.round()} g of ${proteinTarget.round()} '
        'g — ${(proteinTarget - proteinEaten).round()} g short. Protein is '
        'what keeps the weight you lose from being muscle.',
      );
    }
  }
  if (workoutDone != null) {
    wins.add('$workoutDone done');
    lines.add('Training: $workoutDone, $workingSets working sets.');
  } else if (restDay) {
    wins.add('rest day taken');
    lines.add('Training: rest day — recovery is part of the plan.');
  }
  if (weightToday != null && average7 != null) {
    lines.add(
      'Weight: ${weightToday.toStringAsFixed(1)} kg today, '
      '7-day average ${average7.toStringAsFixed(1)} kg.',
    );
  }
  if (steps != null && stepsTarget != null) {
    if (steps >= stepsTarget) wins.add('steps goal hit');
    lines.add(
      'Steps: $steps of $stepsTarget'
      '${steps >= stepsTarget ? ' ✓' : ' — a short walk closes the gap'}.',
    );
  }
  if (nextRoutine != null) lines.add('Next workout: $nextRoutine.');

  final headline = wins.isEmpty
      ? 'Day logged. Tomorrow is a new chance to hit your targets.'
      : 'Good day: ${wins.join(', ')}.';
  return DaySummary(lines, headline: headline);
}
