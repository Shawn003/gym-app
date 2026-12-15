import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/features/activity/presentation/activity_providers.dart';
import 'package:gym_tracker/features/body/presentation/body_providers.dart';
import 'package:gym_tracker/features/history/presentation/history_providers.dart';
import 'package:gym_tracker/features/history/presentation/history_screen.dart';

void main() {
  testWidgets('history calendar lays out without overflow', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          completedSessionsProvider.overrideWith(
            (ref) => Stream.value(const []),
          ),
          cardioHistoryProvider.overrideWith((ref) => Stream.value(const [])),
          stepsHistoryProvider.overrideWith((ref) => Stream.value(const [])),
          weightSeriesProvider.overrideWith((ref) => Stream.value(const [])),
        ],
        child: const MaterialApp(home: HistoryScreen()),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('No workouts on this day.'), findsOneWidget);
  });
}
