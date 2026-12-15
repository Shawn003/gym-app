import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/activity/data/activity_repository.dart';
import 'package:gym_tracker/features/activity/domain/activity.dart';
import 'package:gym_tracker/features/activity/presentation/activity_providers.dart';
import 'package:gym_tracker/features/body/presentation/body_providers.dart';
import 'package:gym_tracker/features/history/presentation/history_providers.dart';
import 'package:gym_tracker/features/history/presentation/history_screen.dart';

class _FakeActivity implements ActivityRepository {
  _FakeActivity(this.cardio);
  final List<CardioSession> cardio;
  final steps = <DaySteps>[];
  final _changes = StreamController<void>.broadcast();
  final updates = <({int id, int minutes, CardioKind kind})>[];

  Stream<T> _live<T>(T Function() read) async* {
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  @override
  Stream<List<CardioSession>> watchCardio({int days = 42}) =>
      _live(() => List.of(cardio));

  @override
  Stream<List<DaySteps>> watchSteps({int days = 42}) =>
      _live(() => List.of(steps));

  @override
  Future<void> saveSteps(DateTime day, int n) async {
    steps.add((day: DateTime(day.year, day.month, day.day), steps: n));
    _changes.add(null);
  }

  @override
  Future<void> updateCardio(
    int id, {
    required DateTime date,
    required CardioKind kind,
    required int minutes,
    required CardioIntensity intensity,
  }) async {
    updates.add((id: id, minutes: minutes, kind: kind));
    final i = cardio.indexWhere((c) => c.id == id);
    cardio[i] = cardio[i].copyWith(kind: kind, minutes: minutes);
    _changes.add(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Calendar shows the day\'s cardio; tap to edit; add steps', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final repo = _FakeActivity([
      CardioSession(
        createdAt: now,
        updatedAt: now,
        id: 7,
        date: now,
        kind: CardioKind.inclineWalk,
        minutes: 20,
        intensity: CardioIntensity.moderate,
      ),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          completedSessionsProvider.overrideWith(
            (ref) => Stream.value(const []),
          ),
          activityRepositoryProvider.overrideWithValue(repo),
          weightSeriesProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        child: const MaterialApp(home: HistoryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Today is selected: its cardio shows under "Cardio & steps".
    expect(find.text('Cardio & steps'), findsOneWidget);
    expect(find.text('Incline Walk · 20 min · moderate'), findsOneWidget);

    // Tap → edit sheet pre-filled → change to Run, +5 min → Save.
    await tester.tap(find.text('Incline Walk · 20 min · moderate'));
    await tester.pumpAndSettle();
    expect(find.text('Edit cardio'), findsOneWidget);
    expect(find.text('20 min'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Run'));
    await tester.tap(find.byTooltip('5 minutes more'));
    await tester.pump();
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.widgetWithText(FilledButton, 'Save'),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.updates.single, (id: 7, minutes: 25, kind: CardioKind.run));
    expect(find.text('Run · 25 min · moderate'), findsOneWidget);

    // Add steps for this day.
    await tester.tap(find.text('Add steps'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '9,250');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();
    expect(repo.steps.single.steps, 9250);
    expect(find.textContaining('9,250 steps'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
