import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/di/providers.dart';
import '../data/body_repository.dart';
import '../domain/weight_trend.dart';
import '../../../core/utils/current_day.dart';

final bodyRepositoryProvider = Provider<BodyRepository>((ref) {
  return BodyRepository(ref.watch(appDatabaseProvider));
});

final profileProvider = StreamProvider<Profile?>((ref) {
  return ref.watch(bodyRepositoryProvider).watchProfile();
});

final bodyMetricsProvider = StreamProvider<List<BodyMetric>>((ref) {
  return ref.watch(bodyRepositoryProvider).watchMetrics();
});

final latestMetricProvider = StreamProvider<BodyMetric?>((ref) {
  return ref.watch(bodyRepositoryProvider).watchLatest();
});

/// All dated weigh-ins, oldest first.
final weightSeriesProvider =
    StreamProvider<List<({DateTime date, double weight})>>((ref) {
      return ref.watch(bodyRepositoryProvider).watchWeightSeries();
    });

/// 7-day average, weekly rate and confidence, as of now.
final weightTrendProvider = Provider<WeightTrend>((ref) {
  ref.watch(currentDayProvider); // recompute when the date changes
  return computeWeightTrend(
    ref.watch(weightSeriesProvider).valueOrNull ?? const [],
    DateTime.now(),
  );
});
