import '../../../core/database/enums.dart';
import 'exercise_class.dart';
import 'models.dart';

/// Drafts Push / Pull / Legs routines from the user's own history, for them to
/// review and edit before saving. Pure — tested on the real backup.
///
/// Each past session is labelled Push, Pull or Legs by where its working sets
/// went; then each routine keeps the exercises that show up in at least
/// [minShare] of its sessions, in their usual order, with the usual number
/// of working sets.

enum SplitDay { push, pull, legs }

extension SplitDayName on SplitDay {
  String get title => switch (this) {
    SplitDay.push => 'Push',
    SplitDay.pull => 'Pull',
    SplitDay.legs => 'Legs',
  };
}

SplitDay? splitDayOf(ExerciseInfo e) {
  final m = e.primaryMuscles.isEmpty ? null : e.primaryMuscles.first;
  return switch (m) {
    Muscle.chest ||
    Muscle.frontDelts ||
    Muscle.sideDelts ||
    Muscle.triceps ||
    Muscle.serratus => SplitDay.push,
    Muscle.lats ||
    Muscle.upperBack ||
    Muscle.traps ||
    Muscle.rearDelts ||
    Muscle.biceps ||
    Muscle.forearms ||
    Muscle.lowerBack => SplitDay.pull,
    Muscle.quads ||
    Muscle.hamstrings ||
    Muscle.glutes ||
    Muscle.calves ||
    Muscle.adductors ||
    Muscle.abductors ||
    Muscle.hipFlexors => SplitDay.legs,
    _ => null,
  };
}

class DraftItem {
  const DraftItem({
    required this.exercise,
    required this.targetSets,
    required this.repMin,
    required this.repMax,
    required this.restSec,
    required this.share,
    this.rangeWhy,
  });

  final ExerciseInfo exercise;
  final int targetSets;
  final int repMin;
  final int repMax;
  final int restSec;

  /// Fraction of this day's sessions that included it (for the "why").
  final double share;

  /// Why the rep range differs from the default, if it does.
  final String? rangeWhy;
}

class DraftRoutine {
  const DraftRoutine({
    required this.day,
    required this.items,
    required this.sessionCount,
  });

  final SplitDay day;
  final List<DraftItem> items;

  /// How many past sessions this draft is based on.
  final int sessionCount;
}

/// The day a session mostly trained (by working sets), or null.
SplitDay? sessionDay(SessionRecord s, Map<int, ExerciseInfo> exercises) {
  final counts = {for (final d in SplitDay.values) d: 0};
  for (final p in s.exercises) {
    final info = exercises[p.exerciseId];
    if (info == null) continue;
    final d = splitDayOf(info);
    if (d == null) continue;
    // Count exercises even with no sets logged, so a session that was set up
    // but not filled in still classifies.
    counts[d] = counts[d]! + (p.workingSets.isEmpty ? 1 : p.workingSets.length);
  }
  final best = counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
  return best.value == 0 ? null : best.key;
}

List<DraftRoutine> draftPplRoutines({
  required List<SessionRecord> sessions,
  required Map<int, ExerciseInfo> exercises,
  double minShare = 0.3,
  int maxPerRoutine = 8,
  int recentSessions = 45,
}) {
  final recent = ([
    ...sessions,
  ]..sort((a, b) => b.date.compareTo(a.date))).take(recentSessions).toList();
  final byDay = {for (final d in SplitDay.values) d: <SessionRecord>[]};
  for (final s in recent) {
    final d = sessionDay(s, exercises);
    if (d != null) byDay[d]!.add(s);
  }

  final drafts = <DraftRoutine>[];
  for (final day in SplitDay.values) {
    final daySessions = byDay[day]!;
    if (daySessions.isEmpty) {
      drafts.add(DraftRoutine(day: day, items: const [], sessionCount: 0));
      continue;
    }
    final appearances = <int, int>{};
    final positions = <int, List<double>>{};
    final setCounts = <int, List<int>>{};
    final reps = <int, List<int>>{};
    for (final s in daySessions) {
      final n = s.exercises.length;
      final seen = <int>{};
      // The same exercise logged twice in one session counts once; its sets
      // add up.
      final setsThisSession = <int, int>{};
      for (var i = 0; i < n; i++) {
        final p = s.exercises[i];
        if (!exercises.containsKey(p.exerciseId)) continue;
        if (seen.add(p.exerciseId)) {
          appearances[p.exerciseId] = (appearances[p.exerciseId] ?? 0) + 1;
          positions
              .putIfAbsent(p.exerciseId, () => [])
              .add(n == 1 ? 0 : i / (n - 1));
        }
        setsThisSession[p.exerciseId] =
            (setsThisSession[p.exerciseId] ?? 0) + p.workingSets.length;
        reps
            .putIfAbsent(p.exerciseId, () => [])
            .addAll(p.workingSets.map((w) => w.reps));
      }
      setsThisSession.forEach((id, w) {
        if (w > 0) setCounts.putIfAbsent(id, () => []).add(w);
      });
    }
    final chosen =
        appearances.entries
            .where((e) => e.value / daySessions.length >= minShare)
            .toList()
          ..sort((a, b) => b.value.compareTo(a.value));
    final kept = chosen.take(maxPerRoutine).map((e) => e.key).toList()
      ..sort((a, b) => _avg(positions[a]!).compareTo(_avg(positions[b]!)));

    drafts.add(
      DraftRoutine(
        day: day,
        sessionCount: daySessions.length,
        items: [
          for (final id in kept)
            () {
              final info = exercises[id]!;
              final range = repRangeFor(info, reps[id] ?? const []);
              return DraftItem(
                exercise: info,
                targetSets: _median(setCounts[id] ?? const [3]).clamp(2, 5),
                repMin: range.repMin,
                repMax: range.repMax,
                restSec: range.restSec,
                share: appearances[id]! / daySessions.length,
                rangeWhy: range.why,
              );
            }(),
        ],
      ),
    );
  }
  return drafts;
}

double _avg(List<double> xs) => xs.reduce((a, b) => a + b) / xs.length;

int _median(List<int> xs) {
  final s = [...xs]..sort();
  return s[s.length ~/ 2];
}
