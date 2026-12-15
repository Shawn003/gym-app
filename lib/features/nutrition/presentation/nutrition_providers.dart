import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/di/providers.dart';
import '../../../core/utils/current_day.dart';
import '../../../core/utils/date_x.dart';
import '../../body/presentation/body_providers.dart';
import '../data/diary_repository.dart';
import '../data/food_library_service.dart';
import '../data/food_repository.dart';
import '../domain/food_library.dart';
import '../domain/diary_entry_view.dart';
import '../../../core/database/enums.dart';
import '../domain/energy.dart';
import '../domain/nutrition_plan.dart';
import '../domain/nutrition_totals.dart';

final foodRepositoryProvider = Provider<FoodRepository>((ref) {
  return FoodRepository(ref.watch(appDatabaseProvider));
});

final diaryRepositoryProvider = Provider<DiaryRepository>((ref) {
  return DiaryRepository(ref.watch(appDatabaseProvider));
});

/// All foods (reactive), alphabetised.
final allFoodsProvider = StreamProvider<List<Food>>((ref) {
  return ref.watch(foodRepositoryProvider).watchAll();
});

/// The day the diary screen is currently showing. Defaults to today;
/// changing it re-queries [diaryEntriesProvider] for that day.
final selectedDiaryDateProvider =
    NotifierProvider<SelectedDiaryDateController, DateTime>(
      SelectedDiaryDateController.new,
    );

class SelectedDiaryDateController extends Notifier<DateTime> {
  @override
  // Follows the real date: after midnight the diary opens on the new today.
  DateTime build() => ref.watch(currentDayProvider);

  void setDate(DateTime date) => state = date.startOfDay;
  void shiftDays(int delta) =>
      state = state.add(Duration(days: delta)).startOfDay;
}

/// Logged entries for [selectedDiaryDateProvider], joined with their food.
final diaryEntriesProvider = StreamProvider<List<DiaryEntryView>>((ref) {
  final date = ref.watch(selectedDiaryDateProvider);
  return ref.watch(diaryRepositoryProvider).watchEntriesForDay(date);
});

/// Summed calories/macros for the selected day.
final diaryTotalsProvider = Provider<NutritionTotals>((ref) {
  final entries = ref.watch(diaryEntriesProvider).valueOrNull ?? const [];
  return sumEntries(entries);
});

/// This week's calorie + protein targets — learned from your weight trend
/// and intake once there's ~2–3 weeks of data, a labelled formula estimate
/// before that. Null until there's at least one weigh-in.
final nutritionPlanProvider = Provider<NutritionPlan?>((ref) {
  final profile = ref.watch(profileProvider).valueOrNull;
  final trend = ref.watch(weightTrendProvider);
  final trendWeight =
      trend.average7 ?? (trend.days.isEmpty ? null : trend.days.last.weight);
  if (trendWeight == null) return null;

  double? bmr;
  double? estimate;
  var basis = 'Mifflin-St Jeor × activity';
  if (profile?.heightCm != null &&
      profile?.sex != null &&
      profile?.birthDate != null) {
    bmr = bmrMifflinStJeor(
      weightKg: trendWeight,
      heightCm: profile!.heightCm!,
      ageYears: ageInYears(profile.birthDate!),
      sex: profile.sex!,
    );
    final activity = profile.activityLevel ?? ActivityLevel.moderatelyActive;
    if (profile.activityLevel == null) {
      basis =
          'Mifflin-St Jeor × "moderately active" — set your activity in '
          'Profile to refine';
    }
    estimate = tdee(bmr: bmr, activityLevel: activity);
  }

  ref.watch(currentDayProvider); // recompute when the date changes
  return planNutrition(
    intake: [
      for (final d
          in ref.watch(dailyIntakeProvider).valueOrNull ??
              const <
                ({
                  DateTime day,
                  double calories,
                  double proteinG,
                  bool complete,
                })
              >[])
        (day: d.day, calories: d.calories, complete: d.complete),
    ],
    weights: ref.watch(weightSeriesProvider).valueOrNull ?? const [],
    trendWeight: trendWeight,
    estimatedMaintenance: estimate,
    bmr: bmr,
    settings: NutritionSettings(
      proteinPerKg: profile?.proteinPerKg ?? 1.8,
      targetLossPct: profile?.targetLossPct ?? 0.6,
    ),
    now: DateTime.now(),
    estimateBasis: basis,
  );
});

/// Foods logged in the last 14 days with counts — powers the Recent and
/// Frequent chips.
final foodUsageProvider =
    StreamProvider<
      List<({Food food, int count, DateTime lastUsed, double lastQuantity})>
    >((ref) => ref.watch(diaryRepositoryProvider).watchFoodUsage());

/// Most recently used foods first (max 8).
final recentFoodsProvider = Provider((ref) {
  final usage = [...?ref.watch(foodUsageProvider).valueOrNull]
    ..sort((a, b) => b.lastUsed.compareTo(a.lastUsed));
  return usage.take(8).toList();
});

/// Most often used foods first (max 8).
final frequentFoodsProvider = Provider((ref) {
  final usage = [...?ref.watch(foodUsageProvider).valueOrNull]
    ..sort((a, b) => b.count.compareTo(a.count));
  return usage.where((u) => u.count >= 2).take(8).toList();
});

/// Logged foods whose calories are still unknown.
final foodsMissingCaloriesProvider = StreamProvider<List<Food>>((ref) {
  return ref.watch(foodRepositoryProvider).watchLoggedWithoutCalories();
});

/// Daily calorie/protein totals (last 6 weeks), oldest first.
final dailyIntakeProvider =
    StreamProvider<
      List<({DateTime day, double calories, double proteinG, bool complete})>
    >((ref) => ref.watch(diaryRepositoryProvider).watchDailyTotals());

final foodProvider = StreamProvider.family<Food?, int>((ref, id) {
  return ref.watch(foodRepositoryProvider).watchById(id);
});

/// Today's entries (independent of the day the diary screen is showing).
final todayEntriesProvider = StreamProvider<List<DiaryEntryView>>((ref) {
  return ref
      .watch(diaryRepositoryProvider)
      .watchEntriesForDay(ref.watch(currentDayProvider));
});

/// Yesterday's entries — for "copy yesterday's meal".
final yesterdayEntriesProvider = StreamProvider<List<DiaryEntryView>>((ref) {
  final today = ref.watch(currentDayProvider);
  return ref
      .watch(diaryRepositoryProvider)
      .watchEntriesForDay(DateTime(today.year, today.month, today.day - 1));
});

final foodLibraryServiceProvider = Provider<FoodLibraryService>((ref) {
  return FoodLibraryService(ref.watch(appDatabaseProvider));
});

/// The bundled Indian food library (IFCT 2017 + INDB + estimates).
final foodLibraryProvider = FutureProvider<List<LibraryFood>>((ref) async {
  return parseFoodLibrary(
    await rootBundle.loadString('assets/food_db/foods.json'),
  );
});

/// Adds any library foods not in the catalogue yet. Watched by the app root
/// so it runs in the background at startup; does nothing once imported.
final foodLibraryImportProvider = FutureProvider<FoodImportPlan?>((ref) async {
  final library = await ref.watch(foodLibraryProvider.future);
  return ref.read(foodLibraryServiceProvider).importLibrary(library);
});
