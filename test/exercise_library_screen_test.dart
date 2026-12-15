import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/exercises/presentation/exercise_library_screen.dart';
import 'package:gym_tracker/features/exercises/presentation/exercise_providers.dart';

Exercise ex(String name, {Equipment equipment = Equipment.barbell}) => Exercise(
  id: name.hashCode,
  name: name,
  primaryMuscles: const [Muscle.chest],
  secondaryMuscles: const [],
  equipment: equipment,
  movementPattern: MovementPattern.isolation,
  difficulty: Difficulty.beginner,
  isCustom: false,
  linkStatus: LinkStatus.unlinked,
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
);

void main() {
  testWidgets('lists exercises and filters live as you search', (tester) async {
    final data = [
      ex('Barbell Bench Press'),
      ex('Dumbbell Curl', equipment: Equipment.dumbbell),
      ex('Cable Lateral Raise', equipment: Equipment.cable),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          allExercisesProvider.overrideWith((ref) => Stream.value(data)),
        ],
        child: const MaterialApp(home: ExerciseLibraryScreen()),
      ),
    );
    await tester.pump();

    // All three render initially.
    expect(find.text('Barbell Bench Press'), findsOneWidget);
    expect(find.text('Dumbbell Curl'), findsOneWidget);
    expect(find.text('Cable Lateral Raise'), findsOneWidget);

    // Typing narrows the list.
    await tester.enterText(find.byType(TextField), 'curl');
    await tester.pump();
    expect(find.text('Dumbbell Curl'), findsOneWidget);
    expect(find.text('Barbell Bench Press'), findsNothing);
    expect(find.text('Cable Lateral Raise'), findsNothing);
  });
}
