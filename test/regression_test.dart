import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/insights/regression.dart';

void main() {
  group('linear regression', () {
    test('fits a perfect line (r2 = 1)', () {
      final fit = fitLinear([(0, 1), (1, 3), (2, 5)]); // y = 2x + 1
      expect(fit, isNotNull);
      expect(fit!.slope, closeTo(2, 1e-9));
      expect(fit.intercept, closeTo(1, 1e-9));
      expect(fit.r2, closeTo(1, 1e-9));
      expect(fit.predict(3), closeTo(7, 1e-9));
    });

    test('returns null for <2 points or no x-variance', () {
      expect(fitLinear([(1, 2)]), isNull);
      expect(fitLinear([(1, 2), (1, 5)]), isNull);
    });
  });
}
