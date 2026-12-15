import '../../../core/utils/one_rep_max.dart';
import 'logged_set.dart';

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Monday (00:00) of the week containing [d].
DateTime weekStart(DateTime d) {
  final day = _dateOnly(d);
  return day.subtract(Duration(days: day.weekday - 1));
}

/// Number of workout dates within the current week.
int workoutsThisWeek(Iterable<DateTime> dates, DateTime now) {
  final start = weekStart(now);
  final end = start.add(const Duration(days: 7));
  return dates.where((d) => !d.isBefore(start) && d.isBefore(end)).length;
}

/// Consecutive weeks (ending at the current or previous week) that contain at
/// least one workout. A rest-week gap breaks the streak.
int weekStreak(Iterable<DateTime> dates, DateTime now) {
  final weeks = dates.map(weekStart).toSet();
  var cursor = weekStart(now);
  if (!weeks.contains(cursor)) {
    final previous = cursor.subtract(const Duration(days: 7));
    if (weeks.contains(previous)) {
      cursor = previous;
    } else {
      return 0;
    }
  }
  var streak = 0;
  while (weeks.contains(cursor)) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 7));
  }
  return streak;
}

/// One point on a time-series trend.
class TrendPoint {
  const TrendPoint(this.date, this.value);
  final DateTime date;
  final double value;
}

/// Total working volume per session, chronologically.
List<TrendPoint> volumeTrend(List<LoggedSet> sets) {
  final bySession = <int, ({DateTime date, double volume})>{};
  for (final s in sets) {
    if (s.isWarmup) continue;
    final current = bySession[s.sessionId];
    bySession[s.sessionId] = (
      date: s.date,
      volume: (current?.volume ?? 0) + s.volume,
    );
  }
  final points =
      bySession.values.map((e) => TrendPoint(e.date, e.volume)).toList()
        ..sort((a, b) => a.date.compareTo(b.date));
  return points;
}

/// Best estimated 1RM per session for a single exercise, chronologically.
List<TrendPoint> e1rmTrend(List<LoggedSet> sets, int exerciseId) {
  final bySession = <int, ({DateTime date, double best})>{};
  for (final s in sets) {
    if (s.isWarmup || s.exerciseId != exerciseId) continue;
    final e = epleyOneRepMax(s.weight, s.reps);
    final current = bySession[s.sessionId];
    if (current == null || e > current.best) {
      bySession[s.sessionId] = (date: s.date, best: e);
    }
  }
  final points =
      bySession.values.map((e) => TrendPoint(e.date, e.best)).toList()
        ..sort((a, b) => a.date.compareTo(b.date));
  return points;
}

/// The exercise with the most working sets (used to pick a 1RM-trend subject).
int? mostLoggedExerciseId(List<LoggedSet> sets) {
  final counts = <int, int>{};
  for (final s in sets) {
    if (s.isWarmup) continue;
    counts[s.exerciseId] = (counts[s.exerciseId] ?? 0) + 1;
  }
  if (counts.isEmpty) return null;
  return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
}
