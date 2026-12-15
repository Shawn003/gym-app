import '../database/enums.dart';

/// Pure unit-conversion helpers. No I/O — fully unit-testable.
///
/// Canonical storage is **kilograms**: weights are always persisted in kg and
/// converted to the user's preferred [Unit] only at the presentation edge.
const double _kgPerLb = 0.45359237;

double kgToLb(double kg) => kg / _kgPerLb;

double lbToKg(double lb) => lb * _kgPerLb;

/// Converts [value] between two units. Returns [value] unchanged when equal.
double convertWeight(double value, {required Unit from, required Unit to}) {
  if (from == to) return value;
  return from == Unit.kg ? kgToLb(value) : lbToKg(value);
}

extension UnitX on Unit {
  /// Short label for UI, e.g. "kg" / "lb".
  String get label => this == Unit.kg ? 'kg' : 'lb';

  /// Sensible default weight increment for +/- steppers.
  double get defaultStep => this == Unit.kg ? 2.5 : 5;
}
