/// Estimated one-rep max using the **Epley formula**:
///
///     1RM = weight * (1 + reps / 30)
///
/// Pure function, no I/O — safe to unit-test and reuse across analytics/ML.
/// Returns `0` for non-positive inputs and returns [weight] exactly for a
/// true single (reps == 1).
double epleyOneRepMax(double weight, int reps) {
  if (weight <= 0 || reps <= 0) return 0;
  if (reps == 1) return weight;
  return weight * (1 + reps / 30.0);
}
