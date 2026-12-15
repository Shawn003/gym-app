import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/features/nutrition/domain/nutrition_plan.dart';
import 'package:gym_tracker/features/training/domain/models.dart';

void main() {
  // A Thursday; the plan uses data up to Monday 28 Sep.
  final now = DateTime(2026, 10, 1, 9);
  final monday = DateTime(2026, 9, 28);

  /// [days] days before Monday: eating [kcal]/day, weight falling [perWeek].
  ({List<DailyIntake> intake, List<WeighIn> weights}) data({
    int days = 21,
    double kcal = 2300,
    double perWeek = -0.5,
    double start = 98,
  }) {
    final intake = <DailyIntake>[];
    final weights = <WeighIn>[];
    for (var i = days; i >= 1; i--) {
      final d = monday.subtract(Duration(days: i));
      intake.add((day: d, calories: kcal, complete: true));
      weights.add((
        date: d.add(const Duration(hours: 7)),
        weight: start + (days - i) * perWeek / 7,
      ));
    }
    return (intake: intake, weights: weights);
  }

  NutritionPlan? plan(
    ({List<DailyIntake> intake, List<WeighIn> weights}) d, {
    double? estimate = 2900,
    double? bmr = 1950,
    double trend = 97,
    NutritionSettings settings = const NutritionSettings(),
  }) => planNutrition(
    intake: d.intake,
    weights: d.weights,
    trendWeight: trend,
    estimatedMaintenance: estimate,
    bmr: bmr,
    settings: settings,
    now: now,
  );

  test('learns maintenance from intake + trend: 2300 kcal while losing '
      '0.5 kg/wk → ≈2850', () {
    final p = plan(data())!;
    expect(p.isEstimate, isFalse);
    // 2300 + 0.5/7 × 7700 = 2850
    expect(p.maintenance, closeTo(2850, 5));
    // 0.6% of 97 kg = 0.582 kg/wk → 640 kcal/day deficit
    expect(p.calorieTarget, closeTo(2850 - 640, 5));
    expect(p.calorieReason, contains('averaged 2300 kcal/day'));
    expect(p.calorieReason, contains('lost 0.50 kg/week'));
  });

  test('not enough data → labelled formula estimate', () {
    final p = plan(data(days: 9))!;
    expect(p.isEstimate, isTrue);
    expect(p.maintenance, 2900);
    expect(p.calorieReason, startsWith('Estimate'));
    expect(p.sufficiency.note, contains('Low confidence'));
  });

  test('incomplete food logs don\'t count toward learning', () {
    final d = data();
    final partial = [
      for (final (i, x) in d.intake.indexed)
        (day: x.day, calories: x.calories, complete: i < 8),
    ];
    final p = plan((intake: partial, weights: d.weights))!;
    expect(p.isEstimate, isTrue);
  });

  test(
    'implausible learned value (under-logging) → falls back to estimate',
    () {
      // "Eating" 900 kcal yet weight flat → maintenance 900 < 1.1 × BMR.
      final p = plan(data(kcal: 900, perWeek: 0))!;
      expect(p.isEstimate, isTrue);
    },
  );

  test('never below BMR', () {
    // Estimate 2100 − 800 deficit = 1300, below a 1900 BMR.
    final p = plan(
      data(days: 5),
      estimate: 2100,
      bmr: 1900,
      settings: const NutritionSettings(targetLossPct: 0.75),
    )!;
    expect(p.calorieTarget, 1900);
    expect(p.calorieReason, contains('raised to your BMR'));
  });

  test('loss rate is clamped to 0.5–0.75%', () {
    final fast = plan(
      data(),
      settings: const NutritionSettings(targetLossPct: 2),
    )!;
    final max = plan(
      data(),
      settings: const NutritionSettings(targetLossPct: 0.75),
    )!;
    expect(fast.calorieTarget, max.calorieTarget);
  });

  test('protein = trend weight × g/kg', () {
    final p = plan(
      data(),
      trend: 96,
      settings: const NutritionSettings(proteinPerKg: 2.0),
    )!;
    expect(p.proteinTargetG, 192);
    expect(p.proteinReason, contains('2.0 g × 96.0 kg'));
  });

  test('same target all week (recomputed from Monday)', () {
    final d = data();
    final thu = plan(d)!;
    final sun = planNutrition(
      intake: d.intake,
      weights: d.weights,
      trendWeight: 97,
      estimatedMaintenance: 2900,
      bmr: 1950,
      settings: const NutritionSettings(),
      now: DateTime(2026, 10, 4, 21),
    )!;
    expect(sun.calorieTarget, thu.calorieTarget);
    expect(sun.weekStart, monday);
  });

  group('cut warnings', () {
    test('losing faster than 1%/week', () {
      expect(
        tooFastWarning(weeklyChangePct: -1.3)!.reason,
        contains('above 1%'),
      );
      expect(tooFastWarning(weeklyChangePct: -0.7), isNull);
      expect(tooFastWarning(weeklyChangePct: null), isNull);
    });

    SessionRecord s(DateTime d, Map<int, double> weights) => SessionRecord(
      id: d.millisecondsSinceEpoch,
      date: d,
      exercises: [
        for (final MapEntry(:key, :value) in weights.entries)
          ExercisePerformance(
            exerciseId: key,
            sets: [SetRecord(value, 8), SetRecord(value, 8)],
          ),
      ],
    );

    test('2+ main lifts weaker two weeks running', () {
      final sessions = [
        s(DateTime(2026, 9, 14), {1: 100, 2: 80, 3: 60}),
        s(DateTime(2026, 9, 21), {1: 95, 2: 75, 3: 60}),
        s(DateTime(2026, 9, 29), {1: 90, 2: 70, 3: 62.5}),
      ];
      final w = liftsDroppingWarning(
        sessions: sessions,
        names: {1: 'Bench', 2: 'Row', 3: 'Squat'},
        now: now,
      );
      expect(w, isNotNull);
      expect(w!.reason, startsWith('Bench, Row got weaker'));
    });

    test('one lift dropping is not a pattern', () {
      final sessions = [
        s(DateTime(2026, 9, 14), {1: 100, 2: 80}),
        s(DateTime(2026, 9, 21), {1: 95, 2: 80}),
        s(DateTime(2026, 9, 29), {1: 90, 2: 82.5}),
      ];
      expect(
        liftsDroppingWarning(sessions: sessions, names: const {}, now: now),
        isNull,
      );
    });

    test('a missed week breaks the "two weeks in a row" chain', () {
      final sessions = [
        s(DateTime(2026, 9, 7), {1: 100, 2: 80}),
        s(DateTime(2026, 9, 21), {1: 95, 2: 75}),
        s(DateTime(2026, 9, 29), {1: 90, 2: 70}),
      ];
      expect(
        liftsDroppingWarning(sessions: sessions, names: const {}, now: now),
        isNull,
      );
    });
  });
}
