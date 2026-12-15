/// Domain enums shared across the data layer.
///
/// All enums are persisted BY NAME (via Drift `textEnum` / JSON converters),
/// never by index. This keeps stored data stable if the order of values ever
/// changes — a requirement for the "never wipe user data" migration rules.
library;

/// Muscle groups used for exercise mapping and (later) muscle-balance analytics.
enum Muscle {
  chest,
  upperBack,
  lats,
  traps,
  lowerBack,
  frontDelts,
  sideDelts,
  rearDelts,
  biceps,
  triceps,
  forearms,
  quads,
  hamstrings,
  glutes,
  calves,
  adductors,
  abductors,
  abs,
  obliques,
  neck,
  hipFlexors,
  serratus,
  fullBody,
}

/// Equipment an exercise requires.
enum Equipment {
  barbell,
  dumbbell,
  machine,
  cable,
  bodyweight,
  kettlebell,
  band,
  smithMachine,
  ezBar,
  trapBar,
  plate,
  medicineBall,
  other,
}

/// Primary movement pattern — drives push:pull / upper:lower balance metrics.
enum MovementPattern {
  horizontalPush,
  verticalPush,
  horizontalPull,
  verticalPull,
  squat,
  hinge,
  lunge,
  carry,
  core,
  rotation,
  isolation,
}

enum Difficulty { beginner, intermediate, advanced }

enum Sex { male, female, other, preferNotToSay }

enum Experience { beginner, intermediate, advanced }

enum Goal { strength, hypertrophy, endurance, fatLoss, generalFitness }

/// Split style for a workout template.
enum SplitType { ppl, upperLower, fullBody, custom }

/// Weight unit. Persisted per-Profile AND snapshotted onto every Session so
/// historical analytics never depend on the user's *current* preference.
enum Unit { kg, lb }

/// Typical daily activity outside of training — drives the TDEE multiplier.
enum ActivityLevel {
  sedentary,
  lightlyActive,
  moderatelyActive,
  veryActive,
  extraActive,
}

/// Which meal a logged food entry belongs to.
enum MealType { breakfast, lunch, dinner, snack }

/// How an exercise is tied to the bundled free-exercise-db entry (images,
/// instructions). Linking only adds metadata — history is never re-mapped.
enum LinkStatus {
  /// Not linked yet; shown in the review screen if it has history.
  unlinked,

  /// Linked by the matcher (exact name / known alias); the user can change it.
  auto,

  /// Linked and confirmed by the user (or added straight from the dataset).
  confirmed,

  /// The user chose "no match" — never suggested again.
  noMatch,
}

/// Compound (multi-joint) vs isolation (single-joint). Drives the default rep
/// range and weight increment in the recommendation engine.
enum Mechanic { compound, isolation }

/// The user's light/dark preference.
enum AppThemeMode { system, light, dark }

/// What the user is doing with bodyweight right now. In a fat-loss phase,
/// holding strength steady counts as a win, not a stall.
enum TrainingPhase { fatLoss, maintain, gain }

/// Kind of cardio session (drives the rough calorie estimate).
enum CardioKind {
  walk,
  inclineWalk,
  run,
  cycle,
  elliptical,
  stairs,
  rowing,
  swim,
  sport,
  other,
}

/// How hard a cardio session felt.
enum CardioIntensity { easy, moderate, hard }
