import '../database/enums.dart';

/// Turns a camelCase enum name into a human "Title Case" label, e.g.
/// `frontDelts` → "Front Delts", `horizontalPush` → "Horizontal Push".
String humanizeEnum(String name) {
  final spaced = name.replaceAllMapped(
    RegExp(r'([a-z0-9])([A-Z])'),
    (m) => '${m[1]} ${m[2]}',
  );
  return spaced[0].toUpperCase() + spaced.substring(1);
}

extension MuscleLabel on Muscle {
  String get label => humanizeEnum(name);
}

extension EquipmentLabel on Equipment {
  String get label => humanizeEnum(name);
}

extension MovementPatternLabel on MovementPattern {
  String get label => humanizeEnum(name);
}

extension DifficultyLabel on Difficulty {
  String get label => humanizeEnum(name);
}

extension SexLabel on Sex {
  String get label => humanizeEnum(name);
}

extension ExperienceLabel on Experience {
  String get label => humanizeEnum(name);
}

extension GoalLabel on Goal {
  String get label => humanizeEnum(name);
}

extension ActivityLevelLabel on ActivityLevel {
  String get label => switch (this) {
    ActivityLevel.sedentary => 'Sedentary (little/no exercise)',
    ActivityLevel.lightlyActive => 'Lightly active (1-3 workouts/week)',
    ActivityLevel.moderatelyActive => 'Moderately active (3-5 workouts/week)',
    ActivityLevel.veryActive => 'Very active (6-7 workouts/week)',
    ActivityLevel.extraActive => 'Extra active (physical job + daily training)',
  };
}

extension MealTypeLabel on MealType {
  String get label => humanizeEnum(name);
}

extension SplitTypeLabel on SplitType {
  String get label => switch (this) {
    SplitType.ppl => 'Push / Pull / Legs',
    SplitType.upperLower => 'Upper / Lower',
    SplitType.fullBody => 'Full Body',
    SplitType.custom => 'Custom',
  };
}

extension MechanicLabel on Mechanic {
  String get label => humanizeEnum(name);
}

extension CardioKindLabel on CardioKind {
  String get label => humanizeEnum(name);
}

extension CardioIntensityLabel on CardioIntensity {
  String get label => humanizeEnum(name);
}
