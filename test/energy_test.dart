import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/nutrition/domain/energy.dart';

void main() {
  group('bmrMifflinStJeor', () {
    test('male formula adds 5', () {
      final bmr = bmrMifflinStJeor(
        weightKg: 80,
        heightCm: 175,
        ageYears: 30,
        sex: Sex.male,
      );
      // 10*80 + 6.25*175 - 5*30 + 5 = 800 + 1093.75 - 150 + 5
      expect(bmr, closeTo(1748.75, 0.01));
    });

    test('female formula subtracts 161', () {
      final bmr = bmrMifflinStJeor(
        weightKg: 60,
        heightCm: 165,
        ageYears: 30,
        sex: Sex.female,
      );
      // 10*60 + 6.25*165 - 5*30 - 161 = 600 + 1031.25 - 150 - 161
      expect(bmr, closeTo(1320.25, 0.01));
    });
  });

  test('activityMultiplier increases with activity level', () {
    final values = ActivityLevel.values.map(activityMultiplier).toList();
    for (var i = 1; i < values.length; i++) {
      expect(values[i], greaterThan(values[i - 1]));
    }
  });

  test('computeEnergyTargets applies a ~500 kcal deficit for fat loss', () {
    final targets = computeEnergyTargets(
      weightKg: 80,
      heightCm: 175,
      ageYears: 30,
      sex: Sex.male,
      activityLevel: ActivityLevel.moderatelyActive,
      goal: Goal.fatLoss,
    );
    expect(targets.calorieTarget, closeTo(targets.tdee - 500, 0.01));
    expect(targets.proteinTargetG, closeTo(80 * 1.8, 0.01));
  });

  test('computeEnergyTargets never drops below the safety floor', () {
    // A very light, low-BMR profile with a big deficit shouldn't go under
    // the 1200 kcal floor.
    final targets = computeEnergyTargets(
      weightKg: 40,
      heightCm: 150,
      ageYears: 70,
      sex: Sex.female,
      activityLevel: ActivityLevel.sedentary,
      goal: Goal.fatLoss,
    );
    expect(targets.calorieTarget, greaterThanOrEqualTo(1200));
  });

  test('computeEnergyTargets is at maintenance (tdee) with no goal', () {
    final targets = computeEnergyTargets(
      weightKg: 80,
      heightCm: 175,
      ageYears: 30,
      sex: Sex.male,
      activityLevel: ActivityLevel.moderatelyActive,
    );
    expect(targets.calorieTarget, closeTo(targets.tdee, 0.01));
  });
}
