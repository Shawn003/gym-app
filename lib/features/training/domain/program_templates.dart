import '../../../core/database/enums.dart';

/// Ready-made training programs for a fat-loss phase. Pure data.
///
/// No split burns fat by itself — the calorie deficit does that. In a cut,
/// training's job is to KEEP muscle and strength, so the weight lost is fat.
/// The programs follow evidence-based rules:
///  * heavy compound lifts first (6–12 reps, 4 sets), accessories after
///    (10–20 reps, 3 sets), every set close to failure;
///  * main lifts stay the same every session, so progress is easy to see;
///  * accessories have 2–3 interchangeable alternatives, and 2 of them switch
///    each session (see variety.dart) — fresh sessions, same muscles;
///  * leg days have at most 5 exercises; push at most 9 (3 chest, 3
///    shoulders, 3 triceps); pull at most 8 — the user's limits.
///
/// Exercises are referenced by NAME: a built-in exercise (on every install,
/// so your logged history carries over) or, for a few variations, an entry
/// from the bundled picture library (saved as an exercise when first used).

class ProgramSlot {
  const ProgramSlot(
    this.exercise,
    this.sets,
    this.repMin,
    this.repMax, {
    required this.restSec,
    this.alternatives = const [],
  });

  final String exercise;
  final int sets;
  final int repMin;
  final int repMax;
  final int restSec;

  /// Interchangeable exercises (same muscle and movement).
  final List<String> alternatives;

  List<String> get options => [exercise, ...alternatives];
}

class ProgramDay {
  const ProgramDay(this.name, this.slots);
  final String name;
  final List<ProgramSlot> slots;
}

class ProgramTemplate {
  const ProgramTemplate({
    required this.id,
    required this.name,
    required this.sessionsPerWeek,
    required this.daysLabel,
    required this.splitType,
    required this.summary,
    required this.whyItWorks,
    required this.bestFor,
    required this.days,
  });

  final String id;
  final String name;

  /// Typical sessions per week (for the weekly-volume check).
  final int sessionsPerWeek;

  /// e.g. "4 days/week", "3–6 days/week".
  final String daysLabel;
  final SplitType splitType;
  final String summary;
  final List<String> whyItWorks;
  final String bestFor;

  /// In rotation order.
  final List<ProgramDay> days;
}

// Rest presets (seconds).
const _heavy = 180, _compound = 150, _medium = 120, _short = 90, _iso = 60;

ProgramSlot _c(
  String e,
  int sets,
  int lo,
  int hi, {
  int rest = _compound,
  List<String> alt = const [],
}) => ProgramSlot(e, sets, lo, hi, restSec: rest, alternatives: alt);
ProgramSlot _i(
  String e,
  int sets,
  int lo,
  int hi, {
  int rest = _iso,
  List<String> alt = const [],
}) => ProgramSlot(e, sets, lo, hi, restSec: rest, alternatives: alt);

// ── Shared slots (with their variations) ────────────────────────────────

final _inclinePress = _c(
  'Incline Dumbbell Press',
  3,
  8,
  12,
  alt: ['Smith Machine Incline Bench Press', 'Incline Barbell Bench Press'],
);
final _chestFly = _i(
  'Pec Deck Fly',
  3,
  12,
  15,
  alt: ['Cable Crossover', 'Low-to-High Cable Fly', 'Dumbbell Fly'],
);
final _shoulderPress = _c(
  'Seated Dumbbell Shoulder Press',
  3,
  8,
  12,
  rest: _medium,
  alt: ['Machine Shoulder Press', 'Arnold Press'],
);
final _lateralRaise = _i(
  'Dumbbell Lateral Raise',
  3,
  12,
  20,
  alt: ['Cable Lateral Raise', 'Seated Side Lateral Raise'],
);
final _rearDelt = _i(
  'Reverse Pec Deck',
  3,
  12,
  20,
  alt: ['Face Pull', 'Cable Rear Delt Fly'],
);
final _pushdown = _i(
  'Triceps Pushdown',
  3,
  10,
  15,
  alt: ['Triceps Pushdown - Rope Attachment', 'Cable Kickback Triceps'],
);
final _overheadTri = _i(
  'Overhead Triceps Extension',
  3,
  10,
  15,
  alt: [
    'Cable Overhead Triceps Extension',
    'Triceps Overhead Extension with Rope',
  ],
);
final _skull = _c(
  'Skull Crusher',
  3,
  8,
  12,
  rest: _short,
  alt: ['Close-Grip Bench Press', 'Triceps Dip'],
);

final _row = _c(
  'Barbell Bent-Over Row',
  3,
  8,
  12,
  alt: ['T-Bar Row', 'Pendlay Row'],
);
final _cableRow = _c(
  'Seated Cable Row',
  3,
  10,
  12,
  rest: _medium,
  alt: ['Machine Row', 'One-Arm Dumbbell Row'],
);
final _straightArm = _i(
  'Straight-Arm Pulldown',
  3,
  12,
  15,
  rest: _short,
  alt: ['Rope Straight-Arm Pulldown', 'Dumbbell Pullover'],
);
final _shrug = _i('Dumbbell Shrug', 3, 10, 15, alt: ['Barbell Shrug']);
final _curl = _i(
  'Barbell Curl',
  3,
  8,
  12,
  rest: _short,
  alt: ['Dumbbell Curl', 'Cable Curl'],
);
final _hammer = _i(
  'Hammer Curl',
  3,
  10,
  15,
  alt: ['Cable Hammer Curls - Rope Attachment', 'Cross-Body Hammer Curl'],
);
final _preacher = _i(
  'Preacher Curl',
  3,
  10,
  15,
  alt: ['Incline Dumbbell Curl', 'Concentration Curl', 'Spider Curl'],
);

final _quadIso = _i(
  'Leg Extension',
  3,
  12,
  15,
  rest: _short,
  alt: ['Bulgarian Split Squat', 'Walking Lunge'],
);
final _legCurl = _i(
  'Seated Leg Curl',
  3,
  10,
  15,
  rest: _short,
  alt: ['Lying Leg Curl'],
);
final _calves = _i(
  'Standing Calf Raise',
  4,
  10,
  15,
  alt: ['Seated Calf Raise', 'Leg Press Calf Raise'],
);

// ── Programs ─────────────────────────────────────────────────────────────

final pushPullLegs = ProgramTemplate(
  id: 'ppl',
  name: 'Push / Pull / Legs',
  sessionsPerWeek: 4,
  daysLabel: '3–6 days/week',
  splitType: SplitType.ppl,
  summary:
      'Push 9 · Pull 8 · Legs 5 exercises · rotates however often you '
      'train',
  bestFor:
      'Training 3–6 days a week with a simple rotation — it just '
      'continues: Push → Pull → Legs → Push…',
  whyItWorks: [
    'Push: 3 chest, 3 shoulder, 3 triceps exercises. Pull: back, traps and 3 '
        'biceps. Legs: 5 focused exercises.',
    'Main lifts (bench, pulldown, hack squat) stay fixed so you can see '
        'progress; 2 accessories switch each session for variety.',
    'At ~4 sessions a week each muscle gets ~10–20 hard sets — the range '
        'that keeps muscle in a deficit.',
  ],
  days: [
    ProgramDay('Push', [
      _c('Barbell Bench Press', 4, 6, 10, rest: _heavy),
      _inclinePress,
      _chestFly,
      _shoulderPress,
      _lateralRaise,
      _rearDelt,
      _pushdown,
      _overheadTri,
      _skull,
    ]),
    ProgramDay('Pull', [
      _c('Lat Pulldown', 4, 8, 12),
      _row,
      _cableRow,
      _straightArm,
      _shrug,
      _curl,
      _hammer,
      _preacher,
    ]),
    ProgramDay('Legs', [
      _c('Hack Squat', 4, 8, 12, rest: _heavy),
      _c('Romanian Deadlift', 4, 8, 12, alt: ['Stiff-Leg Deadlift']),
      _quadIso,
      _legCurl,
      _calves,
    ]),
  ],
);

final upperLower = ProgramTemplate(
  id: 'upper_lower_4',
  name: 'Upper / Lower',
  sessionsPerWeek: 4,
  daysLabel: '4 days/week',
  splitType: SplitType.upperLower,
  summary: '4 days · every muscle 2×/week · leg days max 5 exercises',
  bestFor: 'Cutting with 4 gym days, e.g. Mon/Tue/Thu/Fri.',
  whyItWorks: [
    'Every muscle twice a week — the frequency that best keeps muscle in a '
        'deficit.',
    'Shorter sessions than PPL, with a rest day after every two.',
    'A heavy compound starts every day, so you see straight away if '
        'strength is slipping.',
  ],
  days: [
    ProgramDay('Upper A', [
      _c('Barbell Bench Press', 4, 6, 10, rest: _heavy),
      _row,
      _shoulderPress,
      _c('Lat Pulldown', 3, 8, 12, rest: _medium),
      _lateralRaise,
      _pushdown,
      _curl,
    ]),
    ProgramDay('Lower A', [
      _c('Barbell Back Squat', 4, 6, 10, rest: _heavy),
      _c('Romanian Deadlift', 4, 8, 12),
      _c(
        'Leg Press',
        3,
        10,
        15,
        rest: _medium,
        alt: ['Bulgarian Split Squat', 'Walking Lunge'],
      ),
      _legCurl,
      _calves,
    ]),
    ProgramDay('Upper B', [
      _inclinePress,
      _cableRow,
      _chestFly,
      _c('Lat Pulldown', 3, 10, 12, rest: _medium),
      _rearDelt,
      _overheadTri,
      _hammer,
    ]),
    ProgramDay('Lower B', [
      _c('Hack Squat', 4, 8, 12, rest: _heavy),
      _c('Barbell Hip Thrust', 3, 8, 12),
      _quadIso,
      _i('Lying Leg Curl', 3, 10, 15, rest: _short, alt: ['Seated Leg Curl']),
      _i('Seated Calf Raise', 4, 12, 20, alt: ['Standing Calf Raise']),
    ]),
  ],
);

final fullBody = ProgramTemplate(
  id: 'full_body_3',
  name: 'Full Body',
  sessionsPerWeek: 3,
  daysLabel: '3 days/week',
  splitType: SplitType.fullBody,
  summary: '3 days · whole body each session · least time in the gym',
  bestFor:
      'Busy weeks, or when recovery is poor on low calories. '
      'E.g. Mon/Wed/Fri.',
  whyItWorks: [
    'Each muscle hit 3× a week with modest volume per session — very '
        'efficient for keeping muscle.',
    'A rest day after every session: the easiest split to recover from in a '
        'deficit.',
    'Missing a day costs little — the next session covers everything.',
  ],
  days: [
    ProgramDay('Full Body A', [
      _c('Barbell Back Squat', 3, 6, 10, rest: _heavy),
      _c('Barbell Bench Press', 4, 6, 10, rest: _heavy),
      _row,
      _c('Romanian Deadlift', 3, 8, 12),
      _lateralRaise,
      _calves,
    ]),
    ProgramDay('Full Body B', [
      _c('Leg Press', 3, 10, 15, rest: _medium),
      _shoulderPress,
      _c('Lat Pulldown', 3, 8, 12, rest: _medium),
      _legCurl,
      _inclinePress,
      _curl,
      _pushdown,
    ]),
    ProgramDay('Full Body C', [
      _c('Hack Squat', 4, 8, 12),
      _c('Machine Chest Press', 3, 8, 12, rest: _medium),
      _cableRow,
      _c('Barbell Hip Thrust', 3, 8, 12, rest: _medium),
      _rearDelt,
      _hammer,
      _overheadTri,
      _i('Seated Calf Raise', 4, 12, 20, alt: ['Standing Calf Raise']),
    ]),
  ],
);

final programTemplates = [pushPullLegs, upperLower, fullBody];
