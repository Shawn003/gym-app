import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/core/units/unit_system.dart';

void main() {
  group('unit conversion', () {
    test('kg <-> lb round-trips', () {
      expect(kgToLb(100), closeTo(220.462, 0.001));
      expect(lbToKg(220.462), closeTo(100, 0.001));
      expect(lbToKg(kgToLb(42.5)), closeTo(42.5, 1e-9));
    });

    test('convertWeight is a no-op for matching units', () {
      expect(convertWeight(80, from: Unit.kg, to: Unit.kg), 80);
    });

    test('unit metadata', () {
      expect(Unit.kg.label, 'kg');
      expect(Unit.lb.label, 'lb');
      expect(Unit.kg.defaultStep, 2.5);
      expect(Unit.lb.defaultStep, 5);
    });
  });
}
