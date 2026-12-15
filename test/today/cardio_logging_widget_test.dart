import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/core/utils/enum_label.dart';
import 'package:gym_tracker/features/activity/data/activity_repository.dart';
import 'package:gym_tracker/features/activity/domain/activity.dart';
import 'package:gym_tracker/features/activity/presentation/activity_providers.dart';
import 'package:gym_tracker/features/body/presentation/body_providers.dart';
import 'package:gym_tracker/features/today/presentation/widgets/activity_card.dart';

/// In-memory stand-in for the cardio/steps repository (no database, so no
/// drift stream timers in the widget test).
class _FakeActivityRepo implements ActivityRepository {
  final cardio = <CardioSession>[];
  final _ctrl = StreamController<List<CardioSession>>.broadcast();

  void _emit() => _ctrl.add(List.of(cardio));

  void seed(CardioKind kind, CardioIntensity intensity, {int minutes = 20}) {
    final now = DateTime.now();
    cardio.add(
      CardioSession(
        createdAt: now,
        updatedAt: now,
        id: cardio.length + 1,
        date: now,
        kind: kind,
        minutes: minutes,
        intensity: intensity,
      ),
    );
  }

  @override
  Stream<List<CardioSession>> watchCardio({int days = 42}) async* {
    yield List.of(cardio);
    yield* _ctrl.stream;
  }

  @override
  Stream<List<DaySteps>> watchSteps({int days = 42}) => Stream.value(const []);

  @override
  Future<int> addCardio({
    required DateTime date,
    required CardioKind kind,
    required int minutes,
    required CardioIntensity intensity,
  }) async {
    seed(kind, intensity, minutes: minutes);
    _emit();
    return cardio.length;
  }

  @override
  Future<int> deleteCardio(int id) async {
    cardio.removeWhere((c) => c.id == id);
    _emit();
    return 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _pumpCard(WidgetTester tester, _FakeActivityRepo repo) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activityRepositoryProvider.overrideWithValue(repo),
        profileProvider.overrideWith((ref) => Stream.value(null)),
        weightSeriesProvider.overrideWith((ref) => Stream.value(const [])),
      ],
      child: const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: ActivityCard())),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _sheetSave() => find.descendant(
  of: find.byType(BottomSheet),
  matching: find.widgetWithText(FilledButton, 'Save'),
);

void main() {
  testWidgets('Log cardio → Incline Walk → Save shows the entry, no crash', (
    tester,
  ) async {
    final repo = _FakeActivityRepo();
    await _pumpCard(tester, repo);

    await tester.tap(find.text('Log cardio'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Incline Walk'));
    await tester.pumpAndSettle();
    await tester.tap(_sheetSave());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(BottomSheet), findsNothing);
    expect(repo.cardio.single.kind, CardioKind.inclineWalk);
    expect(find.text('Incline Walk · 20 min · moderate'), findsOneWidget);
  });

  testWidgets('every cardio kind × intensity renders on the Today card', (
    tester,
  ) async {
    final repo = _FakeActivityRepo();
    for (final k in CardioKind.values) {
      for (final i in CardioIntensity.values) {
        repo.seed(k, i);
      }
    }
    await _pumpCard(tester, repo);

    expect(tester.takeException(), isNull);
    for (final k in CardioKind.values) {
      for (final i in CardioIntensity.values) {
        expect(
          find.text('${k.label} · 20 min · ${i.label.toLowerCase()}'),
          findsOneWidget,
        );
      }
    }
  });

  testWidgets('a hard Run logged from the sheet saves its kind and intensity', (
    tester,
  ) async {
    final repo = _FakeActivityRepo();
    await _pumpCard(tester, repo);

    await tester.tap(find.text('Log cardio'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Run'));
    await tester.tap(find.text('Hard'));
    await tester.pumpAndSettle();
    await tester.tap(_sheetSave());
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(repo.cardio.single.kind, CardioKind.run);
    expect(repo.cardio.single.intensity, CardioIntensity.hard);
    expect(find.text('Run · 20 min · hard'), findsOneWidget);
  });
}
