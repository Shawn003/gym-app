import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/features/today/domain/day_summary.dart';

void main() {
  test('a good day says why', () {
    final s = summarizeDay(
      caloriesEaten: 2100,
      caloriesComplete: true,
      calorieTarget: 2300,
      proteinEaten: 170,
      proteinTarget: 175,
      workoutDone: 'Legs',
      workingSets: 22,
      restDay: false,
      nextRoutine: 'Push',
      weightToday: 97.2,
      average7: 97.6,
    );
    expect(s.headline, 'Good day: calories on target, protein hit, Legs done.');
    expect(s.lines.first, contains('200 under target'));
    expect(s.lines.last, 'Next workout: Push.');
  });

  test('over calories and short on protein are said plainly', () {
    final s = summarizeDay(
      caloriesEaten: 2900,
      caloriesComplete: false,
      calorieTarget: 2300,
      proteinEaten: 90,
      proteinTarget: 175,
      workoutDone: null,
      workingSets: 0,
      restDay: true,
      nextRoutine: 'Pull',
      weightToday: null,
      average7: null,
    );
    expect(s.lines.join(' '), contains('600 over target'));
    expect(s.lines.join(' '), contains('85 g short'));
    expect(s.lines.join(' '), contains('real total is higher'));
    expect(s.headline, contains('rest day'));
  });
}
