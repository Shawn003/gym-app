import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../nutrition/domain/nutrition_plan.dart';
import '../../body/presentation/body_providers.dart';
import '../../nutrition/presentation/nutrition_providers.dart';
import '../../training/presentation/training_providers.dart';
import '../../../core/utils/current_day.dart';

/// Today's calorie + protein targets, each with the reason behind them.
typedef DayTargets = ({double calories, double proteinG, String reason});

/// Targets for the Today screen — this week's nutrition plan.
final todayTargetsProvider = Provider<DayTargets?>((ref) {
  final p = ref.watch(nutritionPlanProvider);
  if (p == null) return null;
  return (
    calories: p.calorieTarget,
    proteinG: p.proteinTargetG,
    reason:
        '${p.isEstimate ? 'ESTIMATE. ' : ''}${p.calorieReason} '
        'Protein: ${p.proteinReason}',
  );
});

/// Signs the deficit is too aggressive: losing >1%/week, or 2+ main lifts
/// weaker two weeks running.
final cutWarningsProvider = Provider<List<CutWarning>>((ref) {
  ref.watch(currentDayProvider); // recompute when the date changes
  final trend = ref.watch(weightTrendProvider);
  final infos = ref.watch(exerciseInfoProvider);
  return [
    ?tooFastWarning(weeklyChangePct: trend.weeklyChangePct),
    ?liftsDroppingWarning(
      sessions: ref.watch(sessionRecordsProvider).valueOrNull ?? const [],
      names: {for (final e in infos.values) e.id: e.name},
      now: DateTime.now(),
    ),
  ];
});
