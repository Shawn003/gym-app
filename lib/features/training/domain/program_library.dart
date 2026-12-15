import '../../../core/database/enums.dart';
import 'program_templates.dart';

/// A read-only reference library of well-known programs to browse and pick
/// exercises/days from. Hand-entered from each program's published
/// structure, using only BUILT-IN exercises (so every one has pictures and
/// links to your history). Pure data.
///
/// It never changes how weights/reps are decided: anything you take from it
/// goes through the app's normal double progression, variety and volume
/// rules. Percentage, AMRAP and "speed" work is stored as plain rep ranges
/// (see each program's [LibraryProgram.progressionNote]).

enum ProgramLevel { beginner, intermediate }

enum ProgramGoal { hypertrophy, strengthAndSize }

class LibraryProgram {
  const LibraryProgram({
    required this.id,
    required this.name,
    required this.author,
    required this.source,
    required this.level,
    required this.goal,
    required this.splitLabel,
    required this.summary,
    required this.sessionsPerWeek,
    required this.days,
    this.progressionNote,
  });

  final String id;
  final String name;
  final String author;

  /// Where the structure is published.
  final String source;
  final ProgramLevel level;
  final ProgramGoal goal;

  /// e.g. "Push / Pull / Legs", "Upper / Lower".
  final String splitLabel;
  final String summary;
  final int sessionsPerWeek;

  /// In order through a week.
  final List<ProgramDay> days;

  /// Shown on the program page when the original uses its own progression.
  final String? progressionNote;

  /// Every program here needs a full gym (barbell, dumbbells, cables,
  /// machines) — the equipment filter reflects that.
  String get equipment => 'Full gym';
}

const _note =
    'The original uses its own progression (percentages / AMRAP '
    'sets); here those are rep ranges and the app\'s double progression '
    'decides your weights.';

ProgramSlot _s(String e, int sets, int lo, int hi, [int rest = 90]) =>
    ProgramSlot(e, sets, lo, hi, restSec: rest);
ProgramSlot _h(String e, int sets, int lo, int hi) =>
    ProgramSlot(e, sets, lo, hi, restSec: 180);

// ── Reddit PPL (Metallicadpa) ─────────────────────────────────────────────
final _pplPullA = ProgramDay('Pull A', [
  _h('Conventional Deadlift', 2, 5, 8),
  _s('Lat Pulldown', 3, 8, 12, 120),
  _s('Seated Cable Row', 3, 8, 12, 120),
  _s('Face Pull', 5, 15, 20, 60),
  _s('Hammer Curl', 4, 8, 12, 60),
  _s('Dumbbell Curl', 4, 8, 12, 60),
]);
final _pplPushA = ProgramDay('Push A', [
  _h('Barbell Bench Press', 5, 5, 8),
  _s('Overhead Barbell Press', 3, 8, 12, 120),
  _s('Incline Dumbbell Press', 3, 8, 12, 120),
  _s('Triceps Pushdown', 3, 8, 12, 60),
  _s('Dumbbell Lateral Raise', 3, 15, 20, 60),
  _s('Overhead Triceps Extension', 3, 8, 12, 60),
]);
final _pplLegs = ProgramDay('Legs', [
  _h('Barbell Back Squat', 3, 5, 8),
  _s('Romanian Deadlift', 3, 8, 12, 120),
  _s('Leg Press', 3, 8, 12, 120),
  _s('Lying Leg Curl', 3, 8, 12, 90),
  _s('Standing Calf Raise', 5, 8, 12, 60),
]);
final _pplPullB = ProgramDay('Pull B', [
  _h('Barbell Bent-Over Row', 5, 5, 8),
  _s('Lat Pulldown', 3, 8, 12, 120),
  _s('Seated Cable Row', 3, 8, 12, 120),
  _s('Face Pull', 5, 15, 20, 60),
  _s('Hammer Curl', 4, 8, 12, 60),
  _s('Dumbbell Curl', 4, 8, 12, 60),
]);
final _pplPushB = ProgramDay('Push B', [
  _h('Overhead Barbell Press', 5, 5, 8),
  _s('Barbell Bench Press', 3, 8, 12, 120),
  _s('Incline Dumbbell Press', 3, 8, 12, 120),
  _s('Triceps Pushdown', 3, 8, 12, 60),
  _s('Dumbbell Lateral Raise', 3, 15, 20, 60),
  _s('Overhead Triceps Extension', 3, 8, 12, 60),
]);

final redditPpl = LibraryProgram(
  id: 'reddit_ppl',
  name: 'Reddit PPL',
  author: 'Metallicadpa',
  source: 'r/Fitness wiki',
  level: ProgramLevel.beginner,
  goal: ProgramGoal.strengthAndSize,
  splitLabel: 'Push / Pull / Legs',
  summary:
      'Classic 6-day PPL: a heavy main lift each day, lots of '
      'accessory volume.',
  sessionsPerWeek: 6,
  progressionNote: _note,
  days: [_pplPullA, _pplPushA, _pplLegs, _pplPullB, _pplPushB, _pplLegs],
);

// ── PHUL (Brandon Campbell) ───────────────────────────────────────────────
final phul = LibraryProgram(
  id: 'phul',
  name: 'PHUL',
  author: 'Brandon Campbell',
  source: 'Muscle & Strength',
  level: ProgramLevel.intermediate,
  goal: ProgramGoal.strengthAndSize,
  splitLabel: 'Upper / Lower',
  summary:
      'Power Hypertrophy Upper Lower: two heavy days and two '
      'higher-rep days a week.',
  sessionsPerWeek: 4,
  progressionNote:
      'Power days use 3–5 reps in the original; here 4–6 so '
      'double progression has room to add reps. $_note',
  days: [
    ProgramDay('Upper Power', [
      _h('Barbell Bench Press', 3, 4, 6),
      _s('Incline Dumbbell Press', 3, 6, 10, 120),
      _h('Barbell Bent-Over Row', 3, 4, 6),
      _s('Lat Pulldown', 3, 6, 10, 120),
      _s('Overhead Barbell Press', 3, 5, 8, 120),
      _s('Barbell Curl', 3, 6, 10, 90),
      _s('Skull Crusher', 3, 6, 10, 90),
    ]),
    ProgramDay('Lower Power', [
      _h('Barbell Back Squat', 3, 4, 6),
      _h('Conventional Deadlift', 3, 4, 6),
      _s('Leg Press', 4, 10, 15, 120),
      _s('Lying Leg Curl', 3, 6, 10, 90),
      _s('Standing Calf Raise', 4, 6, 10, 60),
    ]),
    ProgramDay('Upper Hypertrophy', [
      _s('Incline Barbell Bench Press', 3, 8, 12, 120),
      _s('Dumbbell Fly', 3, 8, 12, 90),
      _s('Seated Cable Row', 3, 8, 12, 90),
      _s('One-Arm Dumbbell Row', 3, 8, 12, 90),
      _s('Dumbbell Lateral Raise', 3, 8, 12, 60),
      _s('Incline Dumbbell Curl', 3, 8, 12, 60),
      _s('Cable Overhead Triceps Extension', 3, 8, 12, 60),
    ]),
    ProgramDay('Lower Hypertrophy', [
      _s('Front Squat', 3, 8, 12, 150),
      _s('Walking Lunge', 3, 8, 12, 90),
      _s('Leg Extension', 3, 10, 15, 60),
      _s('Seated Leg Curl', 3, 10, 15, 60),
      _s('Seated Calf Raise', 3, 8, 12, 60),
      _s('Leg Press Calf Raise', 3, 8, 12, 60),
    ]),
  ],
);

// ── PHAT (Layne Norton) ───────────────────────────────────────────────────
final phat = LibraryProgram(
  id: 'phat',
  name: 'PHAT',
  author: 'Layne Norton',
  source: 'Layne Norton (original article)',
  level: ProgramLevel.intermediate,
  goal: ProgramGoal.strengthAndSize,
  splitLabel: 'Power + Hypertrophy',
  summary:
      '2 power days + 3 hypertrophy days. High volume — demanding to '
      'recover from in a deficit.',
  sessionsPerWeek: 5,
  progressionNote:
      'Power days (3–5 reps) are stored as 4–6, and the '
      '"speed sets" (65–70% of your 3–5 rep max) as 6–8 reps. $_note',
  days: [
    ProgramDay('Upper Power', [
      _h('Barbell Bent-Over Row', 3, 4, 6),
      _s('Chin-Up', 2, 6, 10, 120),
      _h('Dumbbell Bench Press', 3, 4, 6),
      _s('Triceps Dip', 2, 6, 10, 120),
      _s('Seated Dumbbell Shoulder Press', 3, 6, 10, 120),
      _s('Barbell Curl', 3, 6, 10, 90),
      _s('Skull Crusher', 3, 6, 10, 90),
    ]),
    ProgramDay('Lower Power', [
      _h('Barbell Back Squat', 3, 4, 6),
      _s('Hack Squat', 2, 6, 10, 150),
      _s('Leg Extension', 2, 6, 10, 90),
      _s('Stiff-Leg Deadlift', 3, 5, 8, 150),
      _s('Lying Leg Curl', 2, 6, 10, 90),
      _s('Standing Calf Raise', 3, 6, 10, 60),
      _s('Seated Calf Raise', 2, 6, 10, 60),
    ]),
    ProgramDay('Back & Shoulders Hypertrophy', [
      _s('Barbell Bent-Over Row', 3, 6, 8, 90),
      _s('Chin-Up', 3, 8, 12, 90),
      _s('Seated Cable Row', 3, 8, 12, 90),
      _s('One-Arm Dumbbell Row', 2, 12, 15, 60),
      _s('Lat Pulldown', 2, 15, 20, 60),
      _s('Seated Dumbbell Shoulder Press', 3, 8, 12, 90),
      _s('Barbell Upright Row', 2, 12, 15, 60),
      _s('Dumbbell Lateral Raise', 3, 12, 20, 60),
    ]),
    ProgramDay('Lower Hypertrophy', [
      _s('Barbell Back Squat', 3, 6, 8, 120),
      _s('Hack Squat', 3, 8, 12, 120),
      _s('Leg Press', 2, 12, 15, 90),
      _s('Leg Extension', 3, 15, 20, 60),
      _s('Romanian Deadlift', 3, 8, 12, 120),
      _s('Lying Leg Curl', 2, 12, 15, 60),
      _s('Seated Leg Curl', 2, 15, 20, 60),
      _s('Donkey Calf Raise', 4, 10, 15, 60),
      _s('Seated Calf Raise', 3, 15, 20, 60),
    ]),
    ProgramDay('Chest & Arms Hypertrophy', [
      _s('Dumbbell Bench Press', 3, 6, 8, 90),
      _s('Incline Dumbbell Press', 3, 8, 12, 90),
      _s('Machine Chest Press', 3, 12, 15, 90),
      _s('Low-to-High Cable Fly', 2, 15, 20, 60),
      _s('Preacher Curl', 3, 8, 12, 60),
      _s('Concentration Curl', 2, 12, 15, 60),
      _s('Spider Curl', 2, 15, 20, 60),
      _s('Overhead Triceps Extension', 3, 8, 12, 60),
      _s('Triceps Pushdown', 2, 12, 15, 60),
      _s('Dumbbell Triceps Kickback', 2, 15, 20, 60),
    ]),
  ],
);

// ── Lyle McDonald's Generic Bulking Routine ───────────────────────────────
final lyleGbr = LibraryProgram(
  id: 'lyle_gbr',
  name: 'Generic Bulking Routine',
  author: 'Lyle McDonald',
  source: 'bodyrecomposition.com',
  level: ProgramLevel.intermediate,
  goal: ProgramGoal.hypertrophy,
  splitLabel: 'Upper / Lower',
  summary:
      'Simple upper/lower, each muscle twice a week with moderate '
      'volume. Easy to recover from.',
  sessionsPerWeek: 4,
  days: [
    ProgramDay('Lower 1', [
      _h('Barbell Back Squat', 3, 6, 8),
      _s('Stiff-Leg Deadlift', 3, 10, 12, 120),
      _s('Leg Press', 2, 10, 12, 120),
      _s('Lying Leg Curl', 2, 10, 12, 90),
      _s('Standing Calf Raise', 3, 6, 8, 60),
      _s('Seated Calf Raise', 2, 10, 12, 60),
    ]),
    ProgramDay('Upper 1', [
      _h('Barbell Bench Press', 3, 6, 8),
      _h('Barbell Bent-Over Row', 3, 6, 8),
      _s('Incline Dumbbell Press', 2, 10, 12, 120),
      _s('Lat Pulldown', 2, 10, 12, 120),
      _s('Triceps Pushdown', 2, 12, 15, 60),
      _s('Barbell Curl', 2, 12, 15, 60),
    ]),
    ProgramDay('Lower 2', [
      _h('Conventional Deadlift', 3, 5, 7),
      _s('Leg Press', 2, 10, 12, 120),
      _s('Seated Leg Curl', 2, 10, 12, 90),
      _s('Standing Calf Raise', 3, 6, 8, 60),
      _s('Seated Calf Raise', 2, 10, 12, 60),
    ]),
    ProgramDay('Upper 2', [
      _h('Overhead Barbell Press', 3, 6, 8),
      _h('Chin-Up', 3, 6, 8),
      _s('Incline Barbell Bench Press', 2, 10, 12, 120),
      _s('Seated Cable Row', 2, 10, 12, 120),
      _s('Overhead Triceps Extension', 2, 12, 15, 60),
      _s('Dumbbell Curl', 2, 12, 15, 60),
    ]),
  ],
);

// ── Upper/Lower Hypertrophy (generic) ─────────────────────────────────────
final upperLowerHypertrophy = LibraryProgram(
  id: 'ul_hypertrophy',
  name: 'Upper / Lower Hypertrophy',
  author: 'Common template',
  source: 'Widely used 4-day hypertrophy split',
  level: ProgramLevel.intermediate,
  goal: ProgramGoal.hypertrophy,
  splitLabel: 'Upper / Lower',
  summary:
      'Machine- and cable-friendly upper/lower with moderate volume. '
      'Joint-friendly in a deficit.',
  sessionsPerWeek: 4,
  days: [
    ProgramDay('Upper A', [
      _s('Incline Dumbbell Press', 3, 8, 12, 120),
      _s('Seated Cable Row', 3, 8, 12, 120),
      _s('Lat Pulldown', 3, 8, 12, 120),
      _s('Machine Shoulder Press', 3, 8, 12, 90),
      _s('Pec Deck Fly', 2, 12, 15, 60),
      _s('Dumbbell Lateral Raise', 3, 12, 20, 60),
      _s('Triceps Pushdown', 2, 10, 15, 60),
      _s('Cable Curl', 2, 10, 15, 60),
    ]),
    ProgramDay('Lower A', [
      _h('Hack Squat', 3, 8, 12),
      _s('Romanian Deadlift', 3, 8, 12, 120),
      _s('Leg Extension', 3, 12, 15, 60),
      _s('Seated Leg Curl', 3, 10, 15, 60),
      _s('Standing Calf Raise', 4, 10, 15, 60),
    ]),
    ProgramDay('Upper B', [
      _h('Barbell Bench Press', 3, 6, 10),
      _s('T-Bar Row', 3, 8, 12, 120),
      _s('Seated Dumbbell Shoulder Press', 3, 8, 12, 90),
      _s('Chin-Up', 3, 6, 10, 120),
      _s('Cable Crossover', 2, 12, 15, 60),
      _s('Reverse Pec Deck', 3, 12, 20, 60),
      _s('Overhead Triceps Extension', 2, 10, 15, 60),
      _s('Hammer Curl', 2, 10, 15, 60),
    ]),
    ProgramDay('Lower B', [
      _s('Leg Press', 3, 10, 15, 120),
      _s('Barbell Hip Thrust', 3, 8, 12, 120),
      _s('Bulgarian Split Squat', 2, 8, 12, 90),
      _s('Lying Leg Curl', 3, 10, 15, 60),
      _s('Seated Calf Raise', 4, 12, 20, 60),
    ]),
  ],
);

// ── Arnold Split ──────────────────────────────────────────────────────────
final _arnoldChestBack = ProgramDay('Chest & Back', [
  _h('Barbell Bench Press', 4, 6, 10),
  _s('Incline Barbell Bench Press', 3, 8, 12, 120),
  _s('Dumbbell Fly', 3, 10, 12, 90),
  _s('Chin-Up', 4, 6, 10, 120),
  _s('Barbell Bent-Over Row', 4, 8, 12, 120),
  _s('Dumbbell Pullover', 3, 10, 12, 90),
]);
final _arnoldShouldersArms = ProgramDay('Shoulders & Arms', [
  _s('Seated Dumbbell Shoulder Press', 4, 6, 10, 120),
  _s('Dumbbell Lateral Raise', 3, 12, 15, 60),
  _s('Barbell Upright Row', 3, 10, 12, 60),
  _s('Barbell Curl', 4, 8, 12, 60),
  _s('Incline Dumbbell Curl', 3, 10, 12, 60),
  _s('Close-Grip Bench Press', 3, 8, 12, 90),
  _s('Skull Crusher', 3, 10, 12, 60),
]);
final _arnoldLegs = ProgramDay('Legs', [
  _h('Barbell Back Squat', 4, 6, 10),
  _s('Leg Press', 3, 10, 12, 120),
  _s('Lying Leg Curl', 3, 10, 12, 90),
  _s('Stiff-Leg Deadlift', 3, 8, 10, 120),
  _s('Standing Calf Raise', 4, 10, 15, 60),
]);

final arnoldSplit = LibraryProgram(
  id: 'arnold',
  name: 'Arnold Split',
  author: 'Arnold Schwarzenegger (classic)',
  source: 'Classic bodybuilding split',
  level: ProgramLevel.intermediate,
  goal: ProgramGoal.hypertrophy,
  splitLabel: 'Chest & Back / Shoulders & Arms / Legs',
  summary:
      '6 days, each muscle twice a week, very high volume — a '
      'bulking-era program; tough in a deficit.',
  sessionsPerWeek: 6,
  days: [
    _arnoldChestBack,
    _arnoldShouldersArms,
    _arnoldLegs,
    _arnoldChestBack,
    _arnoldShouldersArms,
    _arnoldLegs,
  ],
);

// ── Classic 5-day bro split ───────────────────────────────────────────────
final broSplit = LibraryProgram(
  id: 'bro_split',
  name: 'Classic 5-day Bro Split',
  author: 'Classic bodybuilding',
  source: 'Classic body-part split',
  level: ProgramLevel.intermediate,
  goal: ProgramGoal.hypertrophy,
  splitLabel: 'Body-part split',
  summary:
      'One muscle group per day, once a week each. Lower frequency '
      'than the evidence favours for keeping muscle.',
  sessionsPerWeek: 5,
  days: [
    ProgramDay('Chest', [
      _h('Barbell Bench Press', 4, 6, 10),
      _s('Incline Dumbbell Press', 3, 8, 12, 120),
      _s('Machine Chest Press', 3, 10, 12, 90),
      _s('Cable Crossover', 3, 12, 15, 60),
    ]),
    ProgramDay('Back', [
      _s('Lat Pulldown', 4, 8, 12, 120),
      _s('Barbell Bent-Over Row', 4, 6, 10, 120),
      _s('Seated Cable Row', 3, 10, 12, 90),
      _s('Straight-Arm Pulldown', 3, 12, 15, 60),
      _s('Dumbbell Shrug', 3, 10, 15, 60),
    ]),
    ProgramDay('Shoulders', [
      _s('Seated Dumbbell Shoulder Press', 4, 8, 12, 120),
      _s('Dumbbell Lateral Raise', 4, 12, 20, 60),
      _s('Reverse Pec Deck', 3, 12, 20, 60),
      _s('Front Raise', 3, 10, 15, 60),
    ]),
    ProgramDay('Legs', [
      _h('Barbell Back Squat', 4, 6, 10),
      _s('Leg Press', 3, 10, 15, 120),
      _s('Leg Extension', 3, 12, 15, 60),
      _s('Lying Leg Curl', 3, 10, 15, 60),
      _s('Standing Calf Raise', 4, 10, 15, 60),
    ]),
    ProgramDay('Arms', [
      _s('Barbell Curl', 3, 8, 12, 60),
      _s('Skull Crusher', 3, 8, 12, 60),
      _s('Hammer Curl', 3, 10, 15, 60),
      _s('Triceps Pushdown', 3, 10, 15, 60),
      _s('Preacher Curl', 3, 10, 15, 60),
      _s('Overhead Triceps Extension', 3, 10, 15, 60),
    ]),
  ],
);

// ── Fierce 5 (novice) ─────────────────────────────────────────────────────
final _fierceA = ProgramDay('Workout A', [
  _h('Barbell Back Squat', 3, 5, 8),
  _h('Barbell Bench Press', 3, 5, 8),
  _s('Pendlay Row', 3, 8, 10, 120),
  _s('Face Pull', 3, 10, 12, 60),
  _s('Standing Calf Raise', 2, 15, 20, 60),
]);
final _fierceB = ProgramDay('Workout B', [
  _h('Barbell Back Squat', 3, 5, 8),
  _h('Overhead Barbell Press', 3, 5, 8),
  _s('Romanian Deadlift', 3, 8, 10, 120),
  _s('Lat Pulldown', 3, 8, 10, 90),
  _s('Hanging Leg Raise', 2, 10, 15, 60),
]);

final fierce5 = LibraryProgram(
  id: 'fierce5',
  name: 'Fierce 5',
  author: 'r/Fitness community',
  source: 'r/Fitness',
  level: ProgramLevel.beginner,
  goal: ProgramGoal.strengthAndSize,
  splitLabel: 'Full body (A/B)',
  summary:
      '3 short full-body days alternating A and B. The option for busy '
      'or low-energy weeks.',
  sessionsPerWeek: 3,
  progressionNote:
      'The original adds fixed weight each session; here the '
      'app\'s double progression decides.',
  days: [_fierceA, _fierceB, _fierceA],
);

final libraryPrograms = [
  redditPpl,
  phul,
  phat,
  lyleGbr,
  upperLowerHypertrophy,
  arnoldSplit,
  broSplit,
  fierce5,
];

/// [p] as a plan you can "Use" (one routine per day, in rotation order).
/// Days that repeat in the week (Fierce 5 is A/B/A) appear ONCE — the
/// rotation alternates them, so duplicates would only make twin routines.
ProgramTemplate libraryAsTemplate(LibraryProgram p) {
  final seen = <String>{};
  final days = [
    for (final d in p.days)
      if (seen.add(d.name)) d,
  ];
  return ProgramTemplate(
    id: 'library_${p.id}',
    name: p.name,
    sessionsPerWeek: p.sessionsPerWeek,
    daysLabel: '${p.sessionsPerWeek} days/week',
    splitType: switch (p.splitLabel) {
      'Push / Pull / Legs' => SplitType.ppl,
      'Upper / Lower' => SplitType.upperLower,
      'Full body (A/B)' => SplitType.fullBody,
      _ => SplitType.custom,
    },
    summary: p.summary,
    whyItWorks: const [],
    bestFor: '${p.level.label} · ${p.goal.label}',
    days: days,
  );
}

/// Split-type groups for the filter.
const librarySplits = [
  'Push / Pull / Legs',
  'Upper / Lower',
  'Power + Hypertrophy',
  'Chest & Back / Shoulders & Arms / Legs',
  'Body-part split',
  'Full body (A/B)',
];

extension ProgramLevelLabel on ProgramLevel {
  String get label =>
      this == ProgramLevel.beginner ? 'Beginner' : 'Intermediate';
}

extension ProgramGoalLabel on ProgramGoal {
  String get label =>
      this == ProgramGoal.hypertrophy ? 'Hypertrophy' : 'Strength + size';
}
