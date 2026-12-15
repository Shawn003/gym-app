import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/body/data/body_repository.dart';
import 'package:gym_tracker/features/body/presentation/body_providers.dart';
import 'package:gym_tracker/features/exercises/presentation/exercise_providers.dart';
import 'package:gym_tracker/features/sessions/data/session_repository.dart';
import 'package:gym_tracker/features/sessions/domain/session_logic.dart';
import 'package:gym_tracker/features/sessions/presentation/session_providers.dart';
import 'package:gym_tracker/features/sessions/presentation/start_workout.dart';
import 'package:gym_tracker/features/sessions/presentation/widgets/exercise_log_card.dart';
import 'package:gym_tracker/features/training/presentation/training_providers.dart';

/// Records calls; each write waits on [gate] so a second tap lands while the
/// first is still in flight (like a slow database write on a phone).
class _SlowSessionRepo implements SessionRepository {
  Completer<void> gate = Completer<void>();
  int addSetCalls = 0;
  int startCalls = 0;

  @override
  Future<int> addSet(
    int sessionItemId, {
    required double weight,
    required int reps,
    double? rpe,
    int? restSec,
    bool isWarmup = false,
  }) async {
    addSetCalls++;
    await gate.future;
    return addSetCalls;
  }

  @override
  Future<int> startSession({
    int? templateId,
    required DateTime date,
    Unit unit = Unit.kg,
    double? bodyweight,
  }) async {
    startCalls++;
    await gate.future;
    return 42;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _EmptyBodyRepo implements BodyRepository {
  @override
  Future<BodyMetric?> latest() async => null;

  @override
  Future<Profile?> getProfile() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('bug 3: double-tapping "Add set" logs the set once', (
    tester,
  ) async {
    // Real rows for the widget's inputs, read once from a throwaway DB.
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

    final repo = _SlowSessionRepo();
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

    // Warm-up set: no rest timer (keeps the test free of timers).
    await tester.tap(find.text('Warm-up'));
    await tester.pump();
    final addSet = find.widgetWithText(FilledButton, 'Add set');
    await tester.tap(addSet);
    await tester.tap(addSet);
    await tester.pump();
    expect(repo.addSetCalls, 1, reason: 'second tap ignored while saving');

    repo.gate.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);

    // Once saved, the next tap logs the next set as normal.
    await tester.tap(find.text('Warm-up'));
    await tester.pump();
    await tester.tap(addSet);
    await tester.pump();
    expect(repo.addSetCalls, 2);
  });

  testWidgets('bug 5: double-tapping Start creates one workout', (
    tester,
  ) async {
    final repo = _SlowSessionRepo();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Consumer(
            builder: (context, ref, _) => Scaffold(
              body: FilledButton(
                onPressed: () => startWorkout(context, ref),
                child: const Text('Start'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/session/:id',
          builder: (_, state) => Text('session ${state.pathParameters['id']}'),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionRepositoryProvider.overrideWithValue(repo),
          bodyRepositoryProvider.overrideWithValue(_EmptyBodyRepo()),
          activeSessionProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start'));
    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(repo.startCalls, 1, reason: 'second tap ignored while starting');

    repo.gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('session 42'), findsOneWidget);
    expect(repo.startCalls, 1);
  });
}
