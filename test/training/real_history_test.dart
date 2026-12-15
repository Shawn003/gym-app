@Tags(['real-data'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/features/training/domain/models.dart';
import 'package:gym_tracker/features/training/domain/program_templates.dart';
import 'package:gym_tracker/features/training/domain/progression.dart';
import 'package:gym_tracker/features/training/domain/rotation.dart';
import 'package:gym_tracker/features/training/domain/routine_drafter.dart';
import 'package:gym_tracker/features/training/domain/weekly_sets.dart';

import '../support/real_backup.dart';
import '../support/training_fixture.dart';

/// The engine on the user's real Push/Pull/Legs history (Oct 2 backup).
void main() {
  final f = TrainingFixture.from(realBackups.last);
  final drafts = draftPplRoutines(sessions: f.sessions, exercises: f.exercises);
  DraftRoutine day(SplitDay d) => drafts.firstWhere((r) => r.day == d);
  List<String> names(SplitDay d) => [
    for (final i in day(d).items) i.exercise.name,
  ];
  final routines = [
    for (final d in drafts)
      RoutinePlan(
        id: d.day.index + 1,
        name: d.day.title,
        rotationIndex: d.day.index,
        items: [
          for (final i in d.items)
            RoutineItemPlan(
              exerciseId: i.exercise.id,
              targetSets: i.targetSets,
              repMin: i.repMin,
              repMax: i.repMax,
              restSec: i.restSec,
            ),
        ],
      ),
  ];

  group('drafted routines', () {
    test('Push / Pull / Legs each built from ~15 of your sessions', () {
      for (final d in drafts) {
        expect(d.sessionCount, greaterThan(10), reason: d.day.title);
        expect(d.items.length, inInclusiveRange(4, 8), reason: d.day.title);
      }
    });

    test('contain your staple lifts, on the right day', () {
      expect(
        names(SplitDay.push),
        containsAll([
          'Barbell Bench Press',
          'Triceps Pushdown',
          'Dumbbell Lateral Raise',
        ]),
      );
      expect(
        names(SplitDay.pull),
        containsAll(['Lat Pulldown', 'Hammer Curl', 'Seated Cable Row']),
      );
      expect(
        names(SplitDay.legs),
        containsAll(['Leg Extension', 'Standing Calf Raise']),
      );
    });

    test('an exercise logged twice in a session is counted once', () {
      for (final d in drafts) {
        for (final i in d.items) {
          expect(i.share, lessThanOrEqualTo(1.0), reason: i.exercise.name);
        }
      }
    });

    test('rep ranges follow your habits (you do ~15 on pulldowns)', () {
      final pulldown = day(
        SplitDay.pull,
      ).items.firstWhere((i) => i.exercise.name == 'Lat Pulldown');
      expect(pulldown.repMin, greaterThanOrEqualTo(10));
      expect(pulldown.rangeWhy, isNotNull);
    });
  });

  test('after your last workout (Pull, Tue 29 Sep) Legs is next', () {
    final n = nextWorkout(
      completed: f.sessions,
      routines: routines,
      now: DateTime(2026, 10, 2, 9),
    );
    expect(n.lastRoutine!.name, 'Pull');
    expect(n.routine!.name, 'Legs');
    expect(n.restDay, isFalse);
  });

  test('every target for every routine is concrete and explained', () {
    for (final r in routines) {
      for (final item in r.items) {
        final t = targetFor(
          exercise: f.exercises[item.exerciseId]!,
          plan: item,
          history: f.sessions,
          settings: const ProgressionSettings(),
        );
        final name = f.exercises[item.exerciseId]!.name;
        expect(t.sets.length, item.targetSets, reason: name);
        expect(t.weight, isNotNull, reason: '$name has history');
        expect(t.weight!, greaterThanOrEqualTo(0), reason: name);
        expect(t.reason, contains('last time'), reason: name);
        expect(t.lastTime, isNotNull, reason: name);
      }
    }
  });

  test(
    'Hack Squat: flat at 80 kg in a cut → keep building reps, no deload',
    () {
      final item = routines[2].items.firstWhere(
        (i) => f.exercises[i.exerciseId]!.name == 'Hack Squat',
      );
      final t = targetFor(
        exercise: f.named('Hack Squat'),
        plan: item,
        history: f.sessions,
        settings: const ProgressionSettings(),
      );
      expect(t.kind, TargetKind.addRep);
      expect(t.weight, 80);
      expect(t.trend, LiftTrend.maintained);
      expect(t.trendNote, contains('below your best (100 kg × 10'));
    },
  );

  test('weekly hard sets flag your low calves and hamstrings', () {
    final v = {
      for (final m in weeklyHardSets(
        sessions: f.sessions,
        exercises: f.exercises,
        now: DateTime(2026, 10, 2),
      ))
        m.muscle: m,
    };
    expect(v[TrainingMuscle.calves]!.status, VolumeStatus.low);
    expect(v[TrainingMuscle.calves]!.isFar, isTrue);
    expect(v[TrainingMuscle.hamstrings]!.status, VolumeStatus.low);
    expect(v[TrainingMuscle.back]!.status, VolumeStatus.ok);
    expect(v[TrainingMuscle.calves]!.reason, contains('below the ~10–20'));
  });

  test('after switching to the PPL program, your last back day still counts '
      'as Pull → Legs is next (the reported bug)', () {
    final byName = {for (final e in f.exercises.values) e.name: e.id};
    var id = 100;
    final program = [
      for (final d in pushPullLegs.days)
        RoutinePlan(
          id: id++,
          name: d.name,
          rotationIndex: id - 101,
          items: [
            for (final s in d.slots)
              if (byName[s.exercise] case final ex?)
                RoutineItemPlan(
                  exerciseId: ex,
                  targetSets: s.sets,
                  alternatives: [for (final a in s.alternatives) ?byName[a]],
                ),
          ],
        ),
    ];
    final n = nextWorkout(
      completed: f.sessions,
      routines: program,
      now: DateTime(2026, 10, 2, 9),
      exercises: f.exercises,
    );
    expect(n.lastRoutine!.name, 'Pull');
    expect(n.routine!.name, 'Legs');

    // Each of your last 6 workouts is recognised as the right day.
    final last6 = f.sessions.reversed.take(6).toList();
    expect(
      [
        for (final s in last6)
          routineOf(s, program, exercises: f.exercises)?.name,
      ],
      ['Pull', 'Push', 'Legs', 'Pull', 'Push', 'Legs'],
    );
  });
}
