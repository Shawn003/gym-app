import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/body/data/body_repository.dart';
import 'package:gym_tracker/features/body/domain/bmi.dart';

void main() {
  group('BMI', () {
    test('computes and categorises', () {
      final bmi = computeBmi(weightKg: 80, heightCm: 180);
      expect(bmi, closeTo(24.69, 0.01));
      expect(bmiCategory(bmi!), 'Normal');
      expect(bmiCategory(17), 'Underweight');
      expect(bmiCategory(27), 'Overweight');
      expect(bmiCategory(32), 'Obese');
    });

    test('returns null on missing/invalid inputs', () {
      expect(computeBmi(weightKg: null, heightCm: 180), isNull);
      expect(computeBmi(weightKg: 80, heightCm: 0), isNull);
    });
  });

  group('BodyRepository', () {
    test('profile saves once then updates in place', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = BodyRepository(db);

      expect(await repo.getProfile(), isNull);
      await repo.saveProfile(heightCm: 180, unitPref: Unit.kg);
      var p = await repo.getProfile();
      expect(p!.heightCm, 180);

      await repo.saveProfile(heightCm: 182, goal: Goal.hypertrophy);
      final all = await db.select(db.profiles).get();
      expect(all.length, 1); // updated, not duplicated
      expect(all.single.heightCm, 182);
      expect(all.single.goal, Goal.hypertrophy);
    });

    test('latest() returns the most recent metric by date', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = BodyRepository(db);

      await repo.addMetric(date: DateTime(2026, 6, 1), weight: 82);
      await repo.addMetric(date: DateTime(2026, 6, 20), weight: 80.5);
      await repo.addMetric(date: DateTime(2026, 6, 10), weight: 81);

      final latest = await repo.latest();
      expect(latest!.weight, 80.5);
    });
  });
}
