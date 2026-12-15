@Tags(['real-data'])
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/exercises/domain/dataset_exercise.dart';
import 'package:gym_tracker/features/exercises/domain/dataset_mapping.dart';
import 'package:gym_tracker/features/exercises/domain/dataset_matcher.dart';

import '../support/dataset.dart';
import '../support/real_backup.dart';

void main() {
  final all = loadBundledDataset();
  final training = all.where((d) => d.isTraining).toList();
  DatasetExercise named(String n) => all.firstWhere((d) => d.name == n);

  group('bundled dataset', () {
    test('has ~870 exercises, each with a unique id', () {
      expect(all.length, greaterThan(850));
      expect(all.map((d) => d.id).toSet().length, all.length);
    });

    test('every alias points at an exercise that exists', () {
      final names = training.map((d) => d.name).toSet();
      for (final MapEntry(:key, :value) in exerciseAliases.entries) {
        expect(names, contains(value), reason: 'alias "$key"');
        expect(normalizedName(key), key, reason: 'alias keys are normalised');
      }
    });
  });

  group('nameTokens', () {
    void same(String a, String b) =>
        expect(nameTokens(a), nameTokens(b), reason: '"$a" vs "$b"');

    test('treats spelling variants as the same words', () {
      same('Pull-Up', 'Pullups');
      same('Push Up', 'Pushups');
      same('Dumbbell Fly', 'Dumbbell Flyes');
      same('Hammer Curl', 'Hammer Curls');
      same('Barbell Bench Press', 'Barbell Bench Press - Medium Grip');
      same('Barbell Bent-Over Row', 'Bent Over Barbell Row');
      same('Crunch', 'Crunches');
    });

    test('keeps genuinely different exercises apart', () {
      expect(nameTokens('Side Plank'), isNot(nameTokens('Plank')));
      expect(nameTokens('Leg Curl'), isNot(nameTokens('Leg Press')));
    });
  });

  group('matchExercise', () {
    ExerciseMatch match(String name, Equipment eq, List<Muscle> muscles) =>
        matchExercise(
          name: name,
          equipment: eq,
          primaryMuscles: muscles,
          dataset: training,
        );

    test('exact words + compatible equipment links automatically', () {
      final m = match('Goblet Squat', Equipment.dumbbell, [Muscle.quads]);
      expect(m.kind, MatchKind.exact);
      expect(m.best!.name, 'Goblet Squat'); // dataset files it as kettlebell
    });

    test('a known alias links automatically', () {
      final m = match('Pec Deck Fly', Equipment.machine, [Muscle.chest]);
      expect(m.kind, MatchKind.alias);
      expect(m.best!.name, 'Butterfly');
    });

    test('a superset of words is only a suggestion, never auto', () {
      final m = match('Side Plank', Equipment.bodyweight, [Muscle.obliques]);
      expect(m.isAuto, isFalse);
      expect(m.candidates, isNotEmpty);
    });

    test('conflicting equipment blocks an otherwise exact match', () {
      // Dataset "Cable Crunch" is a cable move; a barbell one is not it.
      final m = match('Cable Crunch', Equipment.barbell, [Muscle.abs]);
      expect(m.kind, isNot(MatchKind.exact));
    });

    test('returns at most 5 candidates, best first', () {
      final m = match('Wrist Curl', Equipment.dumbbell, [Muscle.forearms]);
      expect(m.candidates.length, lessThanOrEqualTo(5));
      for (var i = 1; i < m.candidates.length; i++) {
        expect(
          m.candidates[i - 1].score,
          greaterThanOrEqualTo(m.candidates[i].score),
        );
      }
    });
  });

  group('real exercises (Oct 2 backup)', () {
    final exercises = realBackups.last.readTables()['exercises']!;
    final results = {
      for (final e in exercises)
        e['name'] as String: matchExercise(
          name: e['name'] as String,
          equipment: Equipment.values.byName(e['equipment'] as String),
          primaryMuscles: [
            for (final m in jsonDecode(e['primary_muscles'] as String) as List)
              Muscle.values.byName(m as String),
          ],
          dataset: training,
        ),
    };

    test('your most-used lifts link to the right entries', () {
      const expected = {
        'Triceps Pushdown': 'Triceps Pushdown',
        'Dumbbell Lateral Raise': 'Side Lateral Raise',
        'Hammer Curl': 'Hammer Curls',
        'Leg Extension': 'Leg Extensions',
        'Lat Pulldown': 'Wide-Grip Lat Pulldown',
        'Standing Calf Raise': 'Standing Calf Raises',
        'Barbell Bent-Over Row': 'Bent Over Barbell Row',
        'Pec Deck Fly': 'Butterfly',
        'Seated Cable Row': 'Seated Cable Rows',
        'Barbell Bench Press': 'Barbell Bench Press - Medium Grip',
        'Preacher Curl': 'Preacher Curl',
        'Seated Leg Curl': 'Seated Leg Curl',
        'Incline Barbell Bench Press':
            'Barbell Incline Bench Press - Medium Grip',
        'Hack Squat': 'Hack Squat',
        'Leg Press': 'Leg Press',
        'Romanian Deadlift': 'Romanian Deadlift',
      };
      for (final MapEntry(key: ours, value: theirs) in expected.entries) {
        expect(results[ours]!.isAuto, isTrue, reason: ours);
        expect(results[ours]!.best!.name, theirs, reason: ours);
      }
    });

    test('ambiguous names go to review instead of guessing', () {
      for (final name in [
        'Cable Kickback Triceps', // custom; no clear equivalent
        'Belt Squat',
        'Independent Row',
        'Bulgarian Split Squat',
        'Walking Lunge', // dataset has barbell/bodyweight, you use dumbbells
        'Wrist Curl',
        'Side Plank',
      ]) {
        expect(results[name]!.isAuto, isFalse, reason: name);
      }
    });

    test('most exercises link automatically', () {
      final auto = results.values.where((m) => m.isAuto).length;
      expect(auto, greaterThanOrEqualTo(80)); // of 122
    });
  });

  group('dataset mapping', () {
    test('equipment', () {
      expect(equipmentOf(named('Hack Squat')), Equipment.machine);
      expect(equipmentOf(named('Pullups')), Equipment.bodyweight);
      expect(equipmentOf(named('EZ-Bar Skullcrusher')), Equipment.ezBar);
    });

    test('"shoulders" becomes the right delt head from the name', () {
      expect(primaryMusclesOf(named('Side Lateral Raise')), [Muscle.sideDelts]);
      expect(primaryMusclesOf(named('Reverse Machine Flyes')), [
        Muscle.rearDelts,
      ]);
      expect(primaryMusclesOf(named('Standing Military Press')), [
        Muscle.frontDelts,
      ]);
    });

    test('movement pattern and mechanic', () {
      expect(movementPatternOf(named('Barbell Squat')), MovementPattern.squat);
      expect(
        movementPatternOf(named('Wide-Grip Lat Pulldown')),
        MovementPattern.verticalPull,
      );
      expect(
        movementPatternOf(named('Bent Over Barbell Row')),
        MovementPattern.horizontalPull,
      );
      expect(
        movementPatternOf(named('Barbell Bench Press - Medium Grip')),
        MovementPattern.horizontalPush,
      );
      expect(
        movementPatternOf(named('Romanian Deadlift')),
        MovementPattern.hinge,
      );
      expect(mechanicOf(named('Leg Extensions')), Mechanic.isolation);
    });
  });
}
