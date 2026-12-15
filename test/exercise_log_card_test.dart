import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/core/theme/app_theme.dart';
import 'package:gym_tracker/features/sessions/data/session_repository.dart';
import 'package:gym_tracker/features/sessions/domain/session_logic.dart';
import 'package:gym_tracker/features/sessions/presentation/rest_timer.dart';
import 'package:gym_tracker/features/sessions/presentation/session_providers.dart';
import 'package:gym_tracker/features/sessions/presentation/widgets/exercise_log_card.dart';
import 'package:gym_tracker/features/training/domain/progression.dart';
import 'package:gym_tracker/features/training/presentation/training_providers.dart';

Exercise benchRow(int id) => Exercise(
  id: id,
  name: 'Bench Press',
  primaryMuscles: const [Muscle.chest],
  secondaryMuscles: const [],
  equipment: Equipment.barbell,
  movementPattern: MovementPattern.horizontalPush,
  difficulty: Difficulty.intermediate,
  isCustom: false,
  linkStatus: LinkStatus.unlinked,
  createdAt: DateTime(2024),
  updatedAt: DateTime(2024),
);

Widget host(Widget child, List<Override> overrides) => ProviderScope(
  overrides: overrides,
  child: MaterialApp(
    // The real theme — that's where the full-width button size lives.
    theme: AppTheme.dark,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

void main() {
  testWidgets('no target: stepper editor, lays out without overflow', (
    tester,
  ) async {
    final item = SessionItem(
      id: 10,
      sessionId: 5,
      exerciseId: 1,
      orderIndex: 0,
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    );
    await tester.pumpWidget(
      host(
        ExerciseLogCard(
          sessionId: 5,
          item: item,
          exercise: benchRow(1),
          unit: Unit.kg,
        ),
        [
          setsProvider.overrideWith((ref, id) => Stream.value(const [])),
          setSuggestionProvider.overrideWith(
            (ref, arg) async => const SetSuggestion(60, 8),
          ),
          sessionTargetProvider.overrideWith((ref, key) => null),
        ],
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Bench Press'), findsOneWidget);
    expect(find.text('Add set'), findsOneWidget);
  });

  testWidgets('a planned set is logged with ONE tap, then the next is up', (
    tester,
  ) async {
    final item = SessionItem(
      id: 10,
      sessionId: 5,
      exerciseId: 1,
      orderIndex: 0,
      createdAt: DateTime(2024),
      updatedAt: DateTime(2024),
    );
    const target = ExerciseTarget(
      exerciseId: 1,
      kind: TargetKind.increase,
      trend: LiftTrend.progressing,
      sets: [SetTarget(82.5, 8), SetTarget(82.5, 8), SetTarget(82.5, 8)],
      repMin: 8,
      repMax: 10,
      restSec: 150,
      reason: '82.5 kg × 8 — you did 80 kg × 10, 10, 10 last time',
    );
    final repo = _FakeRepo();
    final rest = _FakeRest();

    await tester.pumpWidget(
      host(
        ExerciseLogCard(
          sessionId: 5,
          item: item,
          exercise: benchRow(1),
          unit: Unit.kg,
        ),
        [
          sessionRepositoryProvider.overrideWithValue(repo),
          restTimerProvider.overrideWith(() => rest),
          setsProvider.overrideWith((ref, id) => repo.sets.stream),
          setSuggestionProvider.overrideWith(
            (ref, arg) async => const SetSuggestion(60, 8),
          ),
          sessionTargetProvider.overrideWith((ref, key) => target),
        ],
      ),
    );
    repo.emit();
    await tester.pump();

    expect(find.textContaining('you did 80 kg × 10, 10, 10'), findsOneWidget);
    expect(find.text('82.5 kg × 8'), findsNWidgets(3));
    expect(find.text('Add set'), findsNothing); // one-tap mode

    await tester.tap(find.byIcon(Icons.check).first);
    await tester.pump();

    expect(repo.logged, [(82.5, 8, 150)]);
    expect(rest.started, [150]); // rest timer uses the routine's rest
    expect(find.text('82.5 kg × 8'), findsNWidgets(3)); // 1 logged + 2 planned
  });
}

/// Records addSet calls and feeds them back through the sets stream.
class _FakeRepo implements SessionRepository {
  final sets = StreamController<List<WorkoutSet>>.broadcast();
  final logged = <(double, int, int?)>[];
  final _rows = <WorkoutSet>[];

  void emit() => sets.add(List.of(_rows));

  @override
  Future<int> addSet(
    int sessionItemId, {
    required double weight,
    required int reps,
    double? rpe,
    int? restSec,
    bool isWarmup = false,
  }) async {
    logged.add((weight, reps, restSec));
    _rows.add(
      WorkoutSet(
        id: _rows.length + 1,
        sessionItemId: sessionItemId,
        setNumber: _rows.length + 1,
        weight: weight,
        reps: reps,
        restSec: restSec,
        isWarmup: isWarmup,
        createdAt: DateTime(2024),
        updatedAt: DateTime(2024),
      ),
    );
    emit();
    return _rows.length;
  }

  @override
  Future<List<({double weight, int reps})>> previousWorkingSets(
    int exerciseId, {
    int? excludeSetId,
  }) async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRest extends RestTimerController {
  final started = <int>[];
  @override
  RestTimerState? build() => null;
  @override
  void start(int seconds) => started.add(seconds);
}
