import '../../../core/database/enums.dart';
import 'dataset_exercise.dart';
import 'dataset_mapping.dart';
import 'muscle_group.dart';

/// Matches the user's exercises to free-exercise-db entries. Pure — no I/O.
///
/// Deliberately conservative: an exercise is linked automatically only when
/// the names are the SAME WORDS after normalising (plurals, word order,
/// "medium grip"…) or it's a known gym alias. Everything else goes to the
/// review screen with ranked candidates, so the user decides. Linking only
/// attaches images/instructions — logged history is never re-mapped.

/// How confident a match is.
enum MatchKind {
  /// Same words after normalising → linked automatically.
  exact,

  /// A known gym name for a differently-worded dataset entry → linked
  /// automatically (e.g. "Pec Deck Fly" → "Butterfly").
  alias,

  /// Best guesses only — the user picks in the review screen.
  uncertain,

  /// Nothing plausible.
  none,
}

class MatchCandidate {
  const MatchCandidate(this.exercise, this.score);
  final DatasetExercise exercise;

  /// 0..~1.15; higher is better. Only meaningful for ranking.
  final double score;
}

class ExerciseMatch {
  const ExerciseMatch(this.kind, this.candidates);

  final MatchKind kind;

  /// Best first (at most [maxCandidates]). For exact/alias the first entry is
  /// the linked one.
  final List<MatchCandidate> candidates;

  bool get isAuto => kind == MatchKind.exact || kind == MatchKind.alias;
  DatasetExercise? get best =>
      candidates.isEmpty ? null : candidates.first.exercise;

  static const maxCandidates = 5;
}

/// Common gym names → the dataset's wording. Keys are compared after
/// [normalizedName]; values must be exact dataset names (a unit test checks
/// every target exists, so a dataset update can't silently break these).
const Map<String, String> exerciseAliases = {
  'pec deck fly': 'Butterfly',
  'reverse pec deck': 'Reverse Machine Flyes',
  'dumbbell lateral raise': 'Side Lateral Raise',
  'lat pulldown': 'Wide-Grip Lat Pulldown',
  'conventional deadlift': 'Barbell Deadlift',
  'barbell back squat': 'Barbell Squat',
  'front squat': 'Front Barbell Squat',
  'military press': 'Standing Military Press',
  'overhead barbell press': 'Barbell Shoulder Press',
  'machine shoulder press': 'Machine Shoulder (Military) Press',
  'seated dumbbell shoulder press': 'Dumbbell Shoulder Press',
  'machine chest press': 'Leverage Chest Press',
  'close grip bench press': 'Close-Grip Barbell Bench Press',
  'arnold press': 'Arnold Dumbbell Press',
  'dumbbell curl': 'Dumbbell Bicep Curl',
  'cable curl': 'Standing Biceps Cable Curl',
  'overhead triceps extension': 'Standing Dumbbell Triceps Extension',
  'skull crusher': 'EZ-Bar Skullcrusher',
  't bar row': 'T-Bar Row with Handle',
  'stiff leg deadlift': 'Stiff-Legged Barbell Deadlift',
  'triceps dip': 'Dips - Triceps Version',
  'bench dip': 'Bench Dips',
  'front raise': 'Front Dumbbell Raise',
  'farmers carry': "Farmer's Walk",
  'ab wheel rollout': 'Ab Roller',
  'leg press calf raise': 'Calf Press On The Leg Press Machine',
  'hip adduction machine': 'Thigh Adductor',
  'hip abduction machine': 'Thigh Abductor',
  'cable glute kickback': 'One-Legged Cable Kickback',
  'step up': 'Dumbbell Step Ups',
  'machine row': 'Leverage Iso Row',
  'crunch': 'Crunches',
};

/// Lower-case words joined by single spaces, punctuation removed —
/// the form [exerciseAliases] keys use.
String normalizedName(String name) => name
    .toLowerCase()
    .replaceAll("'", '')
    .split(RegExp(r'[^a-z0-9]+'))
    .where((w) => w.isNotEmpty)
    .join(' ');

/// Words that carry no identity ("Barbell Bench Press - Medium Grip" is the
/// standard bench press).
const _stopWords = {
  'the', 'a', 'an', 'with', 'on', 'to', 'and', 'of', 'for', 'in', //
  'medium', 'grip', 'version', 'exercise',
};

const _synonyms = {
  'db': 'dumbbell',
  'bb': 'barbell',
  'flye': 'fly',
  'flie': 'fly',
  'bicep': 'biceps',
  'tricep': 'triceps',
};

/// Order-independent, singularised word set used for matching.
Set<String> nameTokens(String name) {
  var n = name.toLowerCase().replaceAll("'", '');
  // Glue common two-word forms so "Pull-Up", "Pull Ups", "Pullups" agree.
  n = n
      .replaceAll(RegExp(r'pull[\s-]?ups?\b'), 'pullup')
      .replaceAll(RegExp(r'chin[\s-]?ups?\b'), 'chinup')
      .replaceAll(RegExp(r'push[\s-]?ups?\b'), 'pushup')
      .replaceAll(RegExp(r'sit[\s-]?ups?\b'), 'situp')
      .replaceAll(RegExp(r'push[\s-]?downs?\b'), 'pushdown')
      .replaceAll(RegExp(r'pull[\s-]?downs?\b'), 'pulldown')
      .replaceAll(RegExp(r'skull[\s-]?crushers?\b'), 'skullcrusher')
      .replaceAll(RegExp(r'\be-?z\b'), 'ez');
  final out = <String>{};
  for (var w in n.split(RegExp(r'[^a-z0-9]+'))) {
    if (w.isEmpty || _stopWords.contains(w)) continue;
    w = _singular(w);
    out.add(_synonyms[w] ?? w);
  }
  return out;
}

String _singular(String w) {
  if (w.length <= 3 || w.endsWith('ss') || w.endsWith('us')) return w;
  if (w.endsWith('ches') || w.endsWith('shes')) {
    return w.substring(0, w.length - 2);
  }
  if (w.endsWith('s')) return w.substring(0, w.length - 1);
  return w;
}

/// Equipment pairs the dataset files under one label (Smith machine →
/// "machine", goblet squat → kettlebell, a held plate on a bodyweight move…).
const _equivalentEquipment = [
  {Equipment.barbell, Equipment.ezBar},
  {Equipment.machine, Equipment.smithMachine},
  {Equipment.dumbbell, Equipment.kettlebell},
  {Equipment.bodyweight, Equipment.medicineBall, Equipment.plate},
];

/// Equipment the two sides agree on. "other" (unknown) never conflicts.
bool _equipmentAgrees(Equipment ours, DatasetExercise d) {
  final theirs = equipmentOf(d);
  if (theirs == Equipment.other || ours == Equipment.other) return true;
  if (ours == theirs) return true;
  // The dataset's equipment labels are coarser than ours.
  return _equivalentEquipment.any(
    (g) => g.contains(ours) && g.contains(theirs),
  );
}

bool _musclesOverlap(List<Muscle> ours, DatasetExercise d) {
  final groups = {for (final m in ours) groupOf(m)};
  return primaryMusclesOf(d).any((m) => groups.contains(groupOf(m)));
}

/// Ranks [dataset] for an exercise and decides whether it can be linked
/// automatically. [dataset] should already exclude stretches.
ExerciseMatch matchExercise({
  required String name,
  required Equipment equipment,
  required List<Muscle> primaryMuscles,
  required List<DatasetExercise> dataset,
}) {
  final ours = nameTokens(name);

  // 1. Known alias → auto (if the target is present in this dataset).
  final aliasTarget = exerciseAliases[normalizedName(name)];
  if (aliasTarget != null) {
    for (final d in dataset) {
      if (d.name == aliasTarget) {
        return ExerciseMatch(MatchKind.alias, [
          MatchCandidate(d, 1.15),
          ..._ranked(ours, equipment, primaryMuscles, dataset, exclude: d),
        ]);
      }
    }
  }

  final ranked = _ranked(ours, equipment, primaryMuscles, dataset);
  if (ranked.isEmpty) return const ExerciseMatch(MatchKind.none, []);

  // 2. Same words + compatible equipment → auto. If several dataset entries
  //    tie on the same words (rare), the best-ranked wins only if it's the
  //    only one with matching equipment.
  final exact = [
    for (final c in ranked)
      if (_sameWords(ours, c.exercise) &&
          _equipmentAgrees(equipment, c.exercise))
        c,
  ];
  if (exact.length == 1) {
    return ExerciseMatch(MatchKind.exact, [
      exact.single,
      ...ranked.where((c) => c != exact.single),
    ]);
  }

  // 3. Otherwise: suggestions only.
  return ExerciseMatch(
    ranked.first.score >= 0.4 ? MatchKind.uncertain : MatchKind.none,
    ranked,
  );
}

bool _sameWords(Set<String> ours, DatasetExercise d) {
  final theirs = nameTokens(d.name);
  return theirs.length == ours.length && theirs.containsAll(ours);
}

List<MatchCandidate> _ranked(
  Set<String> ours,
  Equipment equipment,
  List<Muscle> primaryMuscles,
  List<DatasetExercise> dataset, {
  DatasetExercise? exclude,
}) {
  if (ours.isEmpty) return const [];
  final scored = <MatchCandidate>[];
  for (final d in dataset) {
    if (identical(d, exclude)) continue;
    final theirs = nameTokens(d.name);
    final shared = theirs.intersection(ours).length;
    if (shared == 0) continue;
    final jaccard = shared / theirs.union(ours).length;
    final recall = shared / ours.length;
    var score = 0.5 * jaccard + 0.5 * recall;
    if (_equipmentAgrees(equipment, d)) score += 0.1;
    if (_musclesOverlap(primaryMuscles, d)) score += 0.05;
    scored.add(MatchCandidate(d, score));
  }
  scored.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    // Ties: shorter (more generic) names first.
    return byScore != 0
        ? byScore
        : a.exercise.name.length.compareTo(b.exercise.name.length);
  });
  return scored.take(ExerciseMatch.maxCandidates).toList();
}
