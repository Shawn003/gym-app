import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/exercises/presentation/exercise_providers.dart';
import 'package:gym_tracker/features/sessions/data/session_repository.dart';
import 'package:gym_tracker/features/sessions/domain/session_logic.dart';
import 'package:gym_tracker/features/sessions/presentation/session_providers.dart';
import 'package:gym_tracker/features/sessions/presentation/widgets/exercise_log_card.dart';
import 'package:gym_tracker/features/training/presentation/training_providers.dart';

class _RecordingRepo implements SessionRepository {
  final weights = <double>[];

  @override
  Future<int> addSet(
    int sessionItemId, {
    required double weight,
    required int reps,
    double? rpe,
    int? restSec,
    bool isWarmup = false,
  }) async {
    weights.add(weight);
    return weights.length;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('parseWeightInput', () {
    test('accepts dot or comma decimals', () {
      expect(parseWeightInput('102.5'), 102.5);
      expect(parseWeightInput(' 102,5 '), 102.5);
      expect(parseWeightInput('0'), 0);
    });
    test('rejects junk, negatives and silly values', () {
      expect(parseWeightInput(''), isNull);
      expect(parseWeightInput('abc'), isNull);
      expect(parseWeightInput('-5'), isNull);
      expect(parseWeightInput('1001'), isNull);
    });
  });

  testWidgets('tap the weight → type 102,5 → Set → the set logs 102.5', (
    tester,
  ) async {
    late Exercise exercise;
    late SessionItem item;
    await tester.runAsync(() async {
      final db = AppDatabase(NativeDatabase.memory());
      exercise = await (db.select(db.exercises)..limit(1)).getSingle();
      final sessionId = await db
          .into(db.sessions)
          .insert(
            SessionsCompanion.insert(
              startedAt: DateTime.now(),
              unitSnapshot: Unit.kg,
            ),
          );
      final itemId = await db
          .into(db.sessionItems)
          .insert(
            SessionItemsCompanion.insert(
              sessionId: sessionId,
              exerciseId: exercise.id,
              orderIndex: 0,
            ),
          );
      item = await (db.select(
        db.sessionItems,
      )..where((t) => t.id.equals(itemId))).getSingle();
      await db.close();
    });

    final semantics = tester.ensureSemantics();
    final repo = _RecordingRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionRepositoryProvider.overrideWithValue(repo),
          setsProvider.overrideWith((ref, id) => Stream.value(const [])),
          sessionTargetProvider.overrideWith((ref, key) => null),
          setSuggestionProvider.overrideWith(
            (ref, arg) => Completer<SetSuggestion>().future,
          ),
          datasetByIdProvider.overrideWith((ref) => const {}),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ExerciseLogCard(
                sessionId: item.sessionId,
                item: item,
                exercise: exercise,
                unit: Unit.kg,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // The ± buttons are still there.
    expect(find.byTooltip('Increase Weight (kg)'), findsOneWidget);
    expect(find.byTooltip('Decrease Weight (kg)'), findsOneWidget);

    // TalkBack announces it as typeable; tapping the number opens the pad.
    expect(find.bySemanticsLabel(RegExp(r'Type Weight \(kg\)')), findsWidgets);
    await tester.tap(find.text('20'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(find.byType(TextField), '102,5');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Set'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('102.5'), findsOneWidget);

    await tester.tap(find.text('Warm-up')); // no rest timer in the test
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Add set'));
    await tester.pump();
    expect(repo.weights, [102.5]);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
