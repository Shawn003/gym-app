import '../../../core/database/enums.dart';

/// Basal metabolic rate via the Mifflin-St Jeor equation — the standard,
/// widely-validated estimate used by most nutrition coaching (more accurate
/// across body types than the older Harris-Benedict formula).
double bmrMifflinStJeor({
  required double weightKg,
  required double heightCm,
  required int ageYears,
  required Sex sex,
}) {
  final base = 10 * weightKg + 6.25 * heightCm - 5 * ageYears;
  return switch (sex) {
    Sex.male => base + 5,
    Sex.female => base - 161,
    // No published formula splits out other/unspecified; the male/female
    // terms differ by 166 kcal, so split the difference rather than guess.
    Sex.other || Sex.preferNotToSay => base - 78,
  };
}

/// Standard activity-level multipliers (Harris-Benedict/Mifflin convention)
/// applied to BMR to estimate total daily energy expenditure.
double activityMultiplier(ActivityLevel level) => switch (level) {
  ActivityLevel.sedentary => 1.2,
  ActivityLevel.lightlyActive => 1.375,
  ActivityLevel.moderatelyActive => 1.55,
  ActivityLevel.veryActive => 1.725,
  ActivityLevel.extraActive => 1.9,
};

double tdee({required double bmr, required ActivityLevel activityLevel}) =>
    bmr * activityMultiplier(activityLevel);

/// Daily protein target for someone actively training — 1.8 g/kg bodyweight
/// covers the higher end of what the evidence supports for preserving muscle
/// during a fat-loss phase (typical recommended range is 1.6-2.2 g/kg).
double proteinTargetG(double weightKg) => weightKg * 1.8;

/// Never recommend below this many calories/day regardless of how large a
/// deficit the math suggests — an aggressive cut isn't sustainable and risks
/// nutrient/muscle loss. Same floor for any sex; a real minimum needs a
/// dietitian, not an app.
const double _minSafeCalories = 1200;

/// The daily calorie deficit/surplus applied on top of TDEE for each goal.
/// Fat loss uses ~500 kcal/day, which is a well-supported pace for roughly
/// 0.5 kg/week of loss without excessive muscle loss or unsustainable hunger.
double _calorieAdjustmentFor(Goal? goal) => switch (goal) {
  Goal.fatLoss => -500,
  Goal.hypertrophy => 250,
  Goal.strength || Goal.endurance || Goal.generalFitness || null => 0,
};

/// Computed daily energy plan: how much to eat, and how much protein to hit,
/// given a bodyweight, activity level, and goal.
class EnergyTargets {
  const EnergyTargets({
    required this.bmr,
    required this.tdee,
    required this.calorieTarget,
    required this.proteinTargetG,
  });

  final double bmr;
  final double tdee;
  final double calorieTarget;
  final double proteinTargetG;
}

EnergyTargets computeEnergyTargets({
  required double weightKg,
  required double heightCm,
  required int ageYears,
  required Sex sex,
  required ActivityLevel activityLevel,
  Goal? goal,
}) {
  final bmrValue = bmrMifflinStJeor(
    weightKg: weightKg,
    heightCm: heightCm,
    ageYears: ageYears,
    sex: sex,
  );
  final tdeeValue = tdee(bmr: bmrValue, activityLevel: activityLevel);
  final target = tdeeValue + _calorieAdjustmentFor(goal);
  return EnergyTargets(
    bmr: bmrValue,
    tdee: tdeeValue,
    calorieTarget: target < _minSafeCalories ? _minSafeCalories : target,
    proteinTargetG: proteinTargetG(weightKg),
  );
}
