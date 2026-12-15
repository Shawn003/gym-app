import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/app.dart';
import 'package:gym_tracker/core/routing/app_router.dart';
import 'package:gym_tracker/features/activity/presentation/activity_providers.dart';
import 'package:gym_tracker/features/body/presentation/body_providers.dart';
import 'package:gym_tracker/features/exercises/presentation/exercise_providers.dart';
import 'package:gym_tracker/features/nutrition/presentation/nutrition_providers.dart';
import 'package:gym_tracker/features/onboarding/presentation/onboarding_providers.dart';
import 'package:gym_tracker/features/sessions/presentation/session_providers.dart';
import 'package:gym_tracker/features/templates/presentation/template_providers.dart';
import 'package:gym_tracker/features/training/presentation/training_providers.dart';

/// Boots the real widget tree (router + shell + theme). Data providers are
/// stubbed with plain streams so no real database is opened (DB behaviour is
/// covered by the repository tests).
void main() {
  final overrides = [
    profileProvider.overrideWith((ref) => Stream.value(null)),
    latestMetricProvider.overrideWith((ref) => Stream.value(null)),
    diaryEntriesProvider.overrideWith((ref) => Stream.value(const [])),
    templateSummariesProvider.overrideWith((ref) => Stream.value(const [])),
    activeSessionProvider.overrideWith((ref) => Stream.value(null)),
    // Background picture-linking needs the real DB; covered by its own tests.
    autoLinkProvider.overrideWith((ref) async => 0),
    foodLibraryImportProvider.overrideWith((ref) async => null),
    allExercisesProvider.overrideWith((ref) => Stream.value(const [])),
    exerciseUsageProvider.overrideWith((ref) => Stream.value(const {})),
    weightSeriesProvider.overrideWith((ref) => Stream.value(const [])),
    todayEntriesProvider.overrideWith((ref) => Stream.value(const [])),
    yesterdayEntriesProvider.overrideWith((ref) => Stream.value(const [])),
    foodUsageProvider.overrideWith((ref) => Stream.value(const [])),
    foodsMissingCaloriesProvider.overrideWith((ref) => Stream.value(const [])),
    sessionRecordsProvider.overrideWith((ref) => Stream.value(const [])),
    routinePlansProvider.overrideWith((ref) => Stream.value(const [])),
    stepsProvider.overrideWith((ref) => Stream.value(const [])),
    cardioProvider.overrideWith((ref) => Stream.value(const [])),
    abandonedSessionsCleanupProvider.overrideWith((ref) async => 0),
  ];

  /// An existing user (welcome already done / has data).
  final existingUser = [
    ...overrides,
    isNewUserProvider.overrideWith((ref) => Stream.value(false)),
  ];

  Future<void> boot(WidgetTester tester, {bool newUser = false}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: newUser
            ? [
                ...overrides,
                isNewUserProvider.overrideWith((ref) => Stream.value(true)),
              ]
            : existingUser,
        child: const GymTrackerApp(),
      ),
    );
    await tester.pumpAndSettle();
    // The router is app-global: start every test on Today.
    appRouter.go('/today');
    await tester.pumpAndSettle();
  }

  testWidgets('opens on Today with all four tabs', (tester) async {
    await boot(tester);
    for (final tab in ['Today', 'Train', 'Progress', 'Profile']) {
      expect(find.text(tab), findsWidgets);
    }
    expect(find.text('Morning weigh-in'), findsOneWidget);
    expect(find.text('Pick your plan'), findsOneWidget);
    expect(find.text('Food'), findsOneWidget);
    expect(find.text('Quick add'), findsOneWidget);
  });

  testWidgets('Train tab offers to create the first routine', (tester) async {
    await boot(tester);
    await tester.tap(find.text('Train').last);
    await tester.pumpAndSettle();
    expect(find.text('No routines yet'), findsOneWidget);
    expect(find.text('Empty workout'), findsOneWidget);
  });

  testWidgets('a brand-new user gets the welcome, and can reach a '
      'recommended program in 3 taps', (tester) async {
    await boot(tester, newUser: true);
    expect(find.text('Welcome'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
    await tester.tap(find.text('Build muscle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4 days'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A year or more of steady training'));
    await tester.pumpAndSettle();
    expect(find.text('Recommended for you'), findsOneWidget);
    expect(find.text('Start with Upper / Lower Hypertrophy'), findsOneWidget);
    expect(find.text('Other good fits'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an existing user never sees the welcome', (tester) async {
    await boot(tester);
    expect(find.text('Welcome'), findsNothing);
    expect(find.text('Morning weigh-in'), findsOneWidget);
  });
}
