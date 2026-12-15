import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/activity/data/activity_repository.dart';
import 'package:gym_tracker/features/activity/domain/activity.dart';
import 'package:gym_tracker/features/progress/domain/weekly_review.dart';
import 'package:gym_tracker/features/today/domain/day_summary.dart';

void main() {
  final now = DateTime(2026, 10, 2, 20);

  test('cardio calories: (MET − 1) × kg × hours, scaled by effort', () {
    // Incline walk MET 6 → 5 × 95 kg × 0.5 h = 237.5
    expect(
      cardioKcal(
        kind: CardioKind.inclineWalk,
        intensity: CardioIntensity.moderate,
        minutes: 30,
        weightKg: 95,
      ),
      closeTo(237.5, 0.01),
    );
    final easy = cardioKcal(
      kind: CardioKind.walk,
      intensity: CardioIntensity.easy,
      minutes: 60,
      weightKg: 95,
    );
    final hard = cardioKcal(
      kind: CardioKind.walk,
      intensity: CardioIntensity.hard,
      minutes: 60,
      weightKg: 95,
    );
    expect(hard, greaterThan(easy));
  });

  test('steps: ≈0.5 kcal per kg per 1,000', () {
    expect(stepsKcal(10000, 95), 475);
  });

  test('steps week: average of logged days, goal days, today', () {
    final w = stepsWeek(
      [
        (day: DateTime(2026, 9, 20), steps: 20000), // older than 7 days
        (day: DateTime(2026, 9, 30), steps: 6000),
        (day: DateTime(2026, 10, 1), steps: 9000),
        (day: DateTime(2026, 10, 2), steps: 12000),
      ],
      8000,
      now,
    );
    expect(w.today, 12000);
    expect(w.average7, 9000);
    expect(w.daysLogged, 3);
    expect(w.daysHit, 2);
    expect(w.reason(95), contains('every 1,000 steps ≈ 48 kcal'));
  });

  test('steps save once per day (saving again replaces)', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = ActivityRepository(db);
    await repo.saveSteps(DateTime(2026, 10, 2, 9), 4000);
    await repo.saveSteps(DateTime(2026, 10, 2, 21), 11000);
    final rows = await db.select(db.dailySteps).get();
    expect(rows.single.steps, 11000);
    await repo.addCardio(
      date: DateTime(2026, 10, 2),
      kind: CardioKind.cycle,
      minutes: 25,
      intensity: CardioIntensity.easy,
    );
    expect((await db.select(db.cardioSessions).get()).single.minutes, 25);
  });

  test('weekly review nudges low steps and reports cardio', () {
    final r = weeklyReview(
      sessions: const [],
      exercises: const {},
      phase: TrainingPhase.fatLoss,
      intake: const [],
      calorieTarget: null,
      proteinTarget: null,
      weeklyWeightChangePct: null,
      volume: const [],
      now: now,
      avgSteps: 5200,
      stepsTarget: 8000,
      cardioMinutes: 60,
      cardioSessions: 2,
    );
    expect(r.adherence.join(' '), contains('Steps: 5200 a day'));
    expect(r.adherence.join(' '), contains('Cardio: 2 sessions, 60 min'));
    expect(r.changes.join(' '), contains('below your 8000 goal'));
  });

  test('day summary counts the steps goal as a win', () {
    final s = summarizeDay(
      caloriesEaten: 0,
      caloriesComplete: true,
      calorieTarget: null,
      proteinEaten: 0,
      proteinTarget: null,
      workoutDone: null,
      workingSets: 0,
      restDay: true,
      nextRoutine: null,
      weightToday: null,
      average7: null,
      steps: 10500,
      stepsTarget: 8000,
    );
    expect(s.headline, contains('steps goal hit'));
    expect(s.lines.join(' '), contains('Steps: 10500 of 8000 ✓'));
  });
}
