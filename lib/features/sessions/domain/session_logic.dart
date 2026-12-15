import 'dart:math' as math;

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';

/// Default rest between sets, in seconds.
const int defaultRestSeconds = 120;

/// A suggested weight/reps to pre-fill the next set (for ≤2-tap logging).
class SetSuggestion {
  const SetSuggestion(this.weight, this.reps);
  final double weight;
  final int reps;

  @override
  bool operator ==(Object other) =>
      other is SetSuggestion && other.weight == weight && other.reps == reps;

  @override
  int get hashCode => Object.hash(weight, reps);
}

/// The set number to assign to the next set in an item (1-based, gap-tolerant).
int nextSetNumber(List<WorkoutSet> existing) => existing.isEmpty
    ? 1
    : existing.map((s) => s.setNumber).reduce(math.max) + 1;

/// Pure prefill rule: prefer the previous set in THIS exercise, then the most
/// recent set from history, then a unit-appropriate default.
SetSuggestion suggestNext({
  WorkoutSet? lastInItem,
  SetSuggestion? lastHistory,
  required Unit unit,
}) {
  if (lastInItem != null) {
    return SetSuggestion(lastInItem.weight, lastInItem.reps);
  }
  if (lastHistory != null) return lastHistory;
  return SetSuggestion(unit == Unit.kg ? 20 : 45, 10);
}

/// Total working volume (Σ weight × reps, warm-ups excluded) for a set list.
double workingVolume(Iterable<WorkoutSet> sets) =>
    sets.where((s) => !s.isWarmup).fold(0, (sum, s) => sum + s.weight * s.reps);

/// Builds an `endedAt` on the SAME calendar day as [startedAt] (so backdated
/// sessions keep their date), using the current time-of-day.
DateTime endTimeFor(DateTime startedAt) {
  final now = DateTime.now();
  final candidate = DateTime(
    startedAt.year,
    startedAt.month,
    startedAt.day,
    now.hour,
    now.minute,
    now.second,
  );
  // Never end before it started (e.g. backdated session finished quickly).
  return candidate.isBefore(startedAt) ? startedAt : candidate;
}
