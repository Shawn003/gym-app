import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/utils/one_rep_max.dart';

void main() {
  group('epleyOneRepMax', () {
    test('returns the weight itself for a true single', () {
      expect(epleyOneRepMax(100, 1), 100);
    });

    test('applies weight * (1 + reps/30)', () {
      // 100 * (1 + 5/30) = 116.666...
      expect(epleyOneRepMax(100, 5), closeTo(116.6667, 0.0001));
      // 60 * (1 + 10/30) = 80
      expect(epleyOneRepMax(60, 10), closeTo(80, 0.0001));
    });

    test('guards non-positive inputs', () {
      expect(epleyOneRepMax(0, 5), 0);
      expect(epleyOneRepMax(100, 0), 0);
      expect(epleyOneRepMax(-20, 5), 0);
    });
  });
}
