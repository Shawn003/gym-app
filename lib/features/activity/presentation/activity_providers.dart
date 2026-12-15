import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/di/providers.dart';
import '../../body/presentation/body_providers.dart';
import '../data/activity_repository.dart';
import '../domain/activity.dart';
import '../../../core/utils/current_day.dart';
import '../../../core/widgets/undo_snackbar.dart';

/// Deletes a cardio entry with an "Undo" snackbar (shared by the Today card
/// and Cardio history).
Future<void> deleteCardioWithUndo(
  BuildContext context,
  WidgetRef ref,
  CardioSession c,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final repo = ref.read(activityRepositoryProvider);
  await repo.deleteCardio(c.id);
  showUndoSnackBar(messenger, 'Cardio deleted', () => repo.restoreCardio(c));
}

final activityRepositoryProvider = Provider<ActivityRepository>((ref) {
  return ActivityRepository(ref.watch(appDatabaseProvider));
});

final stepsProvider = StreamProvider<List<DaySteps>>((ref) {
  return ref.watch(activityRepositoryProvider).watchSteps();
});

final cardioProvider = StreamProvider<List<CardioSession>>((ref) {
  return ref.watch(activityRepositoryProvider).watchCardio();
});

/// Cardio for the history screen: the last year, not just the 6-week window.
final cardioHistoryProvider = StreamProvider<List<CardioSession>>((ref) {
  return ref.watch(activityRepositoryProvider).watchCardio(days: 365);
});

/// Steps for the Progress calendar: the last year (not just 6 weeks).
final stepsHistoryProvider = StreamProvider<List<DaySteps>>((ref) {
  return ref.watch(activityRepositoryProvider).watchSteps(days: 365);
});

final stepsTargetProvider = Provider<int>((ref) {
  return ref.watch(profileProvider).valueOrNull?.stepsTarget ?? 8000;
});

final stepsWeekProvider = Provider<StepsWeek>((ref) {
  ref.watch(currentDayProvider); // recompute when the date changes
  return stepsWeek(
    ref.watch(stepsProvider).valueOrNull ?? const [],
    ref.watch(stepsTargetProvider),
    DateTime.now(),
  );
});

/// Cardio in the last 7 days.
final cardioThisWeekProvider = Provider<List<CardioSession>>((ref) {
  ref.watch(currentDayProvider); // recompute when the date changes
  final since = DateTime.now().subtract(const Duration(days: 7));
  return [
    for (final c
        in ref.watch(cardioProvider).valueOrNull ?? const <CardioSession>[])
      if (c.date.isAfter(since)) c,
  ];
});
