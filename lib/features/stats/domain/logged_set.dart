import '../../../core/database/enums.dart';

/// A single working/warm-up set flattened with the context needed by all the
/// analytics layers (PRs, dashboard trends, muscle balance). Pure data.
class LoggedSet {
  const LoggedSet({
    required this.sessionId,
    required this.exerciseId,
    required this.exerciseName,
    required this.weight,
    required this.reps,
    required this.isWarmup,
    required this.date,
    this.primaryMuscles = const [],
    this.movementPattern = MovementPattern.isolation,
    this.setNumber = 0,
  });

  final int sessionId;
  final int exerciseId;
  final String exerciseName;
  final double weight;
  final int reps;
  final bool isWarmup;

  /// The session's date (startedAt).
  final DateTime date;

  /// Muscles + movement pattern of the exercise (for muscle-balance analytics).
  final List<Muscle> primaryMuscles;
  final MovementPattern movementPattern;

  /// Order within the exercise in that session (1-based; 0 if unknown).
  final int setNumber;

  double get volume => weight * reps;
}
