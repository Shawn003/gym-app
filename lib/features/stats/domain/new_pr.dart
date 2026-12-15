import '../../../core/utils/one_rep_max.dart';

enum PrKind {
  /// Heaviest weight ever lifted for this exercise.
  heaviest,

  /// Best estimated 1-rep max (more reps at a weight you've done before).
  e1rm,
}

class NewPr {
  const NewPr(this.kind, this.weight, this.reps);
  final PrKind kind;
  final double weight;
  final int reps;
}

/// Is a just-logged set a personal record against every [previous] working
/// set of the same exercise? Warm-ups, empty sets and an exercise's FIRST
/// ever set don't count (nothing to beat yet). Heaviest weight wins over a
/// better estimated 1RM when both are true.
NewPr? newPrFor({
  required double weight,
  required int reps,
  required bool isWarmup,
  required Iterable<({double weight, int reps})> previous,
}) {
  if (isWarmup || weight <= 0 || reps <= 0) return null;
  final prior = [
    for (final p in previous)
      if (p.weight > 0 && p.reps > 0) p,
  ];
  if (prior.isEmpty) return null;
  final maxWeight = prior.map((p) => p.weight).reduce((a, b) => a > b ? a : b);
  if (weight > maxWeight) return NewPr(PrKind.heaviest, weight, reps);
  final maxE1rm = prior
      .map((p) => epleyOneRepMax(p.weight, p.reps))
      .reduce((a, b) => a > b ? a : b);
  if (epleyOneRepMax(weight, reps) > maxE1rm + 0.01) {
    return NewPr(PrKind.e1rm, weight, reps);
  }
  return null;
}
