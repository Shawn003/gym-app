/// Exercise variety: each time you do a routine, exactly [switchesPerSession]
/// slots move on to their next alternative (e.g. Hammer Curl → Rope Hammer
/// Curl → Cross-Body Hammer Curl), so sessions stay fresh without changing
/// everything at once. Main lifts (no alternatives) never change, so their
/// progress stays easy to track. Deterministic and pure — unit-tested.
library;

import 'models.dart';

const switchesPerSession = 2;

/// The exercise for each item the [timesDone]-th time (0 = first time) the
/// routine is done.
List<int> exercisesForSession(RoutinePlan routine, int timesDone) {
  final rotating = [
    for (var i = 0; i < routine.items.length; i++)
      if (routine.items[i].alternatives.isNotEmpty) i,
  ];
  return [
    for (var i = 0; i < routine.items.length; i++)
      () {
        final item = routine.items[i];
        final pos = rotating.indexOf(i);
        if (pos < 0) return item.exerciseId;
        final advanced = _timesAdvanced(pos, rotating.length, timesDone);
        return item.options[advanced % item.options.length];
      }(),
  ];
}

/// How many of sessions 1..[timesDone] moved rotating slot [pos] on: session
/// n switches slots (2n) and (2n+1) modulo the number of rotating slots.
int _timesAdvanced(int pos, int count, int timesDone) {
  var n = 0;
  for (var s = 1; s <= timesDone; s++) {
    final switched = {
      for (var k = 0; k < switchesPerSession; k++)
        (switchesPerSession * (s - 1) + k) % count,
    };
    if (switched.contains(pos)) n++;
  }
  return n;
}

/// How many finished sessions were started from [routine].
int timesDone(RoutinePlan routine, List<SessionRecord> completed) =>
    completed.where((s) => s.templateId == routine.id).length;

/// The routine's items as they'll be done next time (exercise swapped where
/// it's this slot's turn), keeping each slot's sets, reps and rest.
List<({RoutineItemPlan item, int? switchedFrom})> nextSessionItems(
  RoutinePlan routine,
  List<SessionRecord> completed,
) {
  final chosen = exercisesForSession(routine, timesDone(routine, completed));
  return [
    for (var i = 0; i < routine.items.length; i++)
      () {
        final base = routine.items[i];
        final pick = chosen[i];
        return (
          item: RoutineItemPlan(
            exerciseId: pick,
            targetSets: base.targetSets,
            repMin: base.repMin,
            repMax: base.repMax,
            restSec: base.restSec,
            incrementKg: base.incrementKg,
            supersetGroup: base.supersetGroup,
            alternatives: [
              for (final o in base.options)
                if (o != pick) o,
            ],
          ),
          switchedFrom: pick == base.exerciseId ? null : base.exerciseId,
        );
      }(),
  ];
}
