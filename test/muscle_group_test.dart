import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/exercises/domain/muscle_group.dart';

void main() {
  test('every Muscle belongs to exactly one MuscleGroup', () {
    for (final muscle in Muscle.values) {
      final owners = MuscleGroup.values
          .where((g) => muscleGroupMembers[g]!.contains(muscle))
          .toList();
      expect(
        owners,
        hasLength(1),
        reason: '$muscle should belong to exactly one group, found $owners',
      );
    }
  });

  test('musclesInGroup matches the members map', () {
    for (final group in MuscleGroup.values) {
      expect(musclesInGroup(group), muscleGroupMembers[group]);
    }
  });
}
