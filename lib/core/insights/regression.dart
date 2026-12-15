/// Ordinary least-squares fit of `y = slope·x + intercept`. Pure, no I/O — the
/// lightweight "model" behind the on-device forecasts. Explainable by design:
/// slope is the trend, r² is how well the line fits.
class LinearFit {
  const LinearFit({
    required this.slope,
    required this.intercept,
    required this.r2,
    required this.n,
  });

  final double slope;
  final double intercept;

  /// Coefficient of determination (0..1); higher = tighter fit.
  final double r2;
  final int n;

  double predict(double x) => slope * x + intercept;
}

/// Fits a line to [points] (`(x, y)` pairs). Returns null if there are fewer
/// than 2 points or x has no variance (a vertical line has no slope).
LinearFit? fitLinear(List<(double, double)> points) {
  final n = points.length;
  if (n < 2) return null;

  var sumX = 0.0, sumY = 0.0, sumXY = 0.0, sumXX = 0.0;
  for (final (x, y) in points) {
    sumX += x;
    sumY += y;
    sumXY += x * y;
    sumXX += x * x;
  }

  final denom = n * sumXX - sumX * sumX;
  if (denom == 0) return null;

  final slope = (n * sumXY - sumX * sumY) / denom;
  final intercept = (sumY - slope * sumX) / n;

  final meanY = sumY / n;
  var ssTot = 0.0, ssRes = 0.0;
  for (final (x, y) in points) {
    final predicted = slope * x + intercept;
    ssRes += (y - predicted) * (y - predicted);
    ssTot += (y - meanY) * (y - meanY);
  }
  final r2 = ssTot == 0 ? (ssRes == 0 ? 1.0 : 0.0) : 1 - ssRes / ssTot;

  return LinearFit(slope: slope, intercept: intercept, r2: r2, n: n);
}
