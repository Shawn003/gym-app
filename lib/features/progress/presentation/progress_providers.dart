import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../activity/presentation/activity_providers.dart';
import '../../nutrition/presentation/nutrition_providers.dart';
import '../../body/presentation/body_providers.dart';
import '../../training/presentation/training_providers.dart';
import '../domain/weekly_review.dart';
import '../../../core/utils/current_day.dart';

/// The honest weekly summary for the Progress tab.
final weeklyReviewProvider = Provider<WeeklyReview>((ref) {
  ref.watch(currentDayProvider); // recompute when the date changes
  final plan = ref.watch(nutritionPlanProvider);
  final cardio = ref.watch(cardioThisWeekProvider);
  return weeklyReview(
    sessions: ref.watch(sessionRecordsProvider).valueOrNull ?? const [],
    exercises: ref.watch(exerciseInfoProvider),
    phase: ref.watch(progressionSettingsProvider).phase,
    intake: ref.watch(dailyIntakeProvider).valueOrNull ?? const [],
    calorieTarget: plan?.calorieTarget,
    proteinTarget: plan?.proteinTargetG,
    weeklyWeightChangePct: ref.watch(weightTrendProvider).weeklyChangePct,
    volume: ref.watch(weeklyVolumeProvider),
    now: DateTime.now(),
    avgSteps: ref.watch(stepsWeekProvider).average7,
    stepsTarget: ref.watch(stepsTargetProvider),
    cardioMinutes: cardio.fold(0, (s, c) => s + c.minutes),
    cardioSessions: cardio.length,
  );
});
