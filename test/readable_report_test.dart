import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/backup/domain/readable_report.dart';

void main() {
  test('empty input says so, not an empty report', () {
    expect(buildReadableReport(const []), contains('No workouts or food'));
  });

  test('renders a workout day with exercises, sets and total volume', () {
    final report = buildReadableReport([
      ReportDay(
        date: DateTime(2026, 9, 20),
        sessions: [
          ReportSession(
            startedAt: DateTime(2026, 9, 20, 8, 0),
            endedAt: DateTime(2026, 9, 20, 8, 45),
            bodyweightSnapshot: 78.5,
            unit: Unit.kg,
            exercises: [
              ReportExercise(
                name: 'Barbell Bench Press',
                sets: [
                  ReportSet(weight: 60, reps: 10, isWarmup: false),
                  ReportSet(weight: 60, reps: 8, isWarmup: false),
                ],
              ),
            ],
          ),
        ],
        foods: const [],
      ),
    ]);

    expect(report, contains('Sunday, 20 September 2026'));
    expect(report, contains('45 min'));
    expect(report, contains('bodyweight 78.5 kg'));
    expect(report, contains('Barbell Bench Press: 2 sets — 60kg×10, 60kg×8'));
    // (60*10) + (60*8) = 1080
    expect(report, contains('Total working volume: 1080 kg'));
  });

  test('renders food grouped by meal, flags unknown-calorie entries', () {
    final report = buildReadableReport([
      ReportDay(
        date: DateTime(2026, 9, 20),
        sessions: const [],
        foods: [
          const ReportFoodEntry(
            foodName: 'White Rice, cooked',
            servingLabel: '100 g',
            quantity: 2,
            calories: 130,
            proteinG: 2.7,
            mealType: MealType.lunch,
          ),
          const ReportFoodEntry(
            foodName: "Grandma's Home Curry",
            servingLabel: '1 bowl',
            quantity: 1,
            calories: null,
            proteinG: 0,
            mealType: MealType.lunch,
          ),
        ],
      ),
    ]);

    expect(report, contains('Lunch:'));
    expect(report, contains('White Rice, cooked (2 × 100 g) — 260 kcal'));
    expect(
      report,
      contains("Grandma's Home Curry (1 × 1 bowl) (calories unknown)"),
    );
    expect(report, contains('Day total: 260+ kcal'));
  });

  test('sorts days chronologically regardless of input order', () {
    final report = buildReadableReport([
      ReportDay(
        date: DateTime(2026, 9, 27),
        sessions: const [],
        foods: const [
          ReportFoodEntry(
            foodName: 'Boiled Egg',
            servingLabel: '1 egg',
            quantity: 1,
            calories: 70,
            proteinG: 6,
            mealType: MealType.dinner,
          ),
        ],
      ),
      ReportDay(
        date: DateTime(2026, 9, 20),
        sessions: const [],
        foods: const [
          ReportFoodEntry(
            foodName: 'Puttu',
            servingLabel: '1 piece',
            quantity: 1,
            calories: 150,
            proteinG: 3,
            mealType: MealType.breakfast,
          ),
        ],
      ),
    ]);

    expect(
      report.indexOf('20 September'),
      lessThan(report.indexOf('27 September')),
    );
  });
}
