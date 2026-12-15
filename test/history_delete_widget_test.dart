import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/features/activity/presentation/activity_providers.dart';
import 'package:gym_tracker/features/body/presentation/body_providers.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/history/presentation/history_screen.dart';
import 'package:gym_tracker/features/history/presentation/session_detail_screen.dart';
import 'package:gym_tracker/features/sessions/data/session_repository.dart';
import 'package:gym_tracker/features/sessions/presentation/session_providers.dart';

/// In-memory sessions (no database → no drift stream timers in the test).
class _FakeSessionRepo implements SessionRepository {
  _FakeSessionRepo(this.sessions);

  final List<Session> sessions;
  final _changes = StreamController<void>.broadcast();

  Stream<T> _live<T>(T Function() read) async* {
    yield read();
    await for (final _ in _changes.stream) {
      yield read();
    }
  }

  @override
  Stream<List<Session>> watchCompletedSessions() =>
      _live(() => List.of(sessions));

  @override
  Stream<Session?> watchSession(int id) =>
      _live(() => sessions.where((s) => s.id == id).firstOrNull);

  @override
  Stream<List<WorkoutSet>> watchSetsForSession(int sessionId) =>
      Stream.value(const []);

  @override
  Future<int> deleteSession(int id) async {
    sessions.removeWhere((s) => s.id == id);
    _changes.add(null);
    return 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Session _workoutToday(int id) {
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, now.day, 0, 30);
  return Session(
    createdAt: start,
    updatedAt: start,
    id: id,
    startedAt: start,
    endedAt: start.add(const Duration(hours: 1)),
    unitSnapshot: Unit.kg,
  );
}

/// Mirrors the real app: History lives inside a StatefulShellRoute branch
/// (its own nested navigator, like Progress > Calendar), and the workout
/// detail screen is pushed on the ROOT navigator.
Future<_FakeSessionRepo> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final repo = _FakeSessionRepo([_workoutToday(1)]);
  final rootKey = GlobalKey<NavigatorState>();
  final router = GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/progress',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => Scaffold(body: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/today',
                builder: (_, _) => const Text('today tab'),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/progress',
                builder: (_, _) =>
                    const Scaffold(body: HistoryScreen(showAppBar: false)),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/history/session/:id',
        parentNavigatorKey: rootKey,
        builder: (_, state) => SessionDetailScreen(
          sessionId: int.parse(state.pathParameters['id']!),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionRepositoryProvider.overrideWithValue(repo),
        cardioHistoryProvider.overrideWith((ref) => Stream.value(const [])),
        stepsHistoryProvider.overrideWith((ref) => Stream.value(const [])),
        weightSeriesProvider.overrideWith((ref) => Stream.value(const [])),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.byType(ListTile), findsOneWidget, reason: 'workout is listed');
  return repo;
}

Future<void> _confirmDelete(WidgetTester tester) async {
  expect(find.byType(AlertDialog), findsOneWidget);
  await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
  await tester.pumpAndSettle();
}

void _expectCalendarStillShowingAndWorkoutGone(
  WidgetTester tester,
  _FakeSessionRepo repo,
) {
  expect(tester.takeException(), isNull);
  expect(find.byType(AlertDialog), findsNothing, reason: 'dialog closed');
  expect(find.byType(HistoryScreen), findsOneWidget, reason: 'not blank');
  expect(find.text('No workouts on this day.'), findsOneWidget);
  expect(repo.sessions, isEmpty);
}

void main() {
  testWidgets('delete via the three-dot menu: dialog closes, calendar stays', (
    tester,
  ) async {
    final repo = await _pumpApp(tester);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete workout'));
    await tester.pumpAndSettle();
    await _confirmDelete(tester);

    _expectCalendarStillShowingAndWorkoutGone(tester, repo);
  });

  testWidgets('delete by swipe: dialog closes, calendar stays', (tester) async {
    final repo = await _pumpApp(tester);

    await tester.drag(find.byType(Dismissible), const Offset(-800, 0));
    await tester.pumpAndSettle();
    await _confirmDelete(tester);

    _expectCalendarStillShowingAndWorkoutGone(tester, repo);
  });

  testWidgets('cancel keeps the workout and the calendar', (tester) async {
    final repo = await _pumpApp(tester);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete workout'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(find.byType(ListTile), findsOneWidget);
    expect(repo.sessions, hasLength(1));
  });

  testWidgets('delete from the workout detail screen returns to the calendar', (
    tester,
  ) async {
    final repo = await _pumpApp(tester);

    await tester.tap(find.byType(ListTile));
    await tester.pumpAndSettle();
    expect(find.byType(SessionDetailScreen), findsOneWidget);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete workout'));
    await tester.pumpAndSettle();
    await _confirmDelete(tester);

    expect(find.byType(SessionDetailScreen), findsNothing);
    _expectCalendarStillShowingAndWorkoutGone(tester, repo);
  });
}
