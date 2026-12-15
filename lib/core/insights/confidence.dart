/// How much to trust an insight given how much data backs it. Replaces the
/// old 10/20/30-workout feature locks: every insight shows immediately, with
/// an honest label when the data is thin.
enum Confidence { low, medium, high }

/// Data needed for an insight + what you have → confidence and a short note.
class DataSufficiency {
  const DataSufficiency({
    required this.have,
    required this.needForMedium,
    required this.needForHigh,
    this.unit = 'session',
  });

  final int have;
  final int needForMedium;
  final int needForHigh;

  /// Singular noun for what's being counted ("session", "weigh-in", "week").
  final String unit;

  Confidence get level => have >= needForHigh
      ? Confidence.high
      : have >= needForMedium
          ? Confidence.medium
          : Confidence.low;

  /// How many more until the next confidence level (0 when high).
  int get missing => switch (level) {
        Confidence.low => needForMedium - have,
        Confidence.medium => needForHigh - have,
        Confidence.high => 0,
      };

  /// e.g. "Low confidence: needs ~4 more sessions". Null when high.
  String? get note {
    if (level == Confidence.high) return null;
    final n = missing;
    final label = level == Confidence.low ? 'Low confidence' : 'Fair confidence';
    return '$label: needs ~$n more $unit${n == 1 ? '' : 's'}';
  }
}
