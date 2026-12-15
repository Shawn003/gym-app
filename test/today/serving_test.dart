import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/features/nutrition/domain/serving.dart';

void main() {
  test('recognises weight/volume servings', () {
    expect(measuredServing('100 g'), (amount: 100.0, unit: 'g'));
    expect(measuredServing('250ml'), (amount: 250.0, unit: 'ml'));
    expect(measuredServing('30 grams'), (amount: 30.0, unit: 'g'));
    expect(measuredServing('1 piece'), isNull);
    expect(measuredServing('pieces'), isNull);
  });

  test('numbers with a comma or a dot', () {
    expect(parseLocaleNumber('1,5'), 1.5);
    expect(parseLocaleNumber(' 2.25 '), 2.25);
    expect(parseLocaleNumber(''), isNull);
    expect(parseLocaleNumber('abc'), isNull);
  });

  test('your real entry: 250 × "100 g" Kappa Beef → meant 250 g', () {
    expect(suspiciousQuantityFix(250, '100 g'), 2.5);
    expect(suspiciousQuantityFix(6.5, '100 g'), isNull); // 650 g is plausible
    expect(suspiciousQuantityFix(4, 'pieces'), isNull);
  });
}
