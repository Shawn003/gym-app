/// Body Mass Index helpers. Pure — no I/O.
///
/// BMI = weight(kg) / height(m)^2
double? computeBmi({double? weightKg, double? heightCm}) {
  if (weightKg == null || heightCm == null || heightCm <= 0 || weightKg <= 0) {
    return null;
  }
  final meters = heightCm / 100.0;
  return weightKg / (meters * meters);
}

/// Standard WHO BMI category for an adult.
String bmiCategory(double bmi) {
  if (bmi < 18.5) return 'Underweight';
  if (bmi < 25) return 'Normal';
  if (bmi < 30) return 'Overweight';
  return 'Obese';
}
