import 'package:intl/intl.dart';

import '../../../core/database/enums.dart';
import '../../../core/utils/enum_label.dart';

/// One logged set, flattened for the report (no DB types — pure & testable).
class ReportSet {
  const ReportSet({
    required this.weight,
    required this.reps,
    required this.isWarmup,
  });
  final double weight;
  final int reps;
  final bool isWarmup;
}

class ReportExercise {
  const ReportExercise({required this.name, required this.sets});
  final String name;
  final List<ReportSet> sets;
}

class ReportSession {
  const ReportSession({
    required this.startedAt,
    this.endedAt,
    this.bodyweightSnapshot,
    required this.unit,
    required this.exercises,
  });
  final DateTime startedAt;
  final DateTime? endedAt;
  final double? bodyweightSnapshot;
  final Unit unit;
  final List<ReportExercise> exercises;
}

class ReportFoodEntry {
  const ReportFoodEntry({
    required this.foodName,
    required this.servingLabel,
    required this.quantity,
    required this.calories,
    required this.proteinG,
    required this.mealType,
  });
  final String foodName;
  final String servingLabel;
  final double quantity;
  final double? calories; // null = unknown
  final double proteinG;
  final MealType mealType;
}

/// One calendar day's activity, ready to render.
class ReportDay {
  const ReportDay({
    required this.date,
    required this.sessions,
    required this.foods,
  });
  final DateTime date;
  final List<ReportSession> sessions;
  final List<ReportFoodEntry> foods;
}

/// Renders [days] as a plain-text log, oldest first — meant to be read by a
/// person (or fed to an AI) without needing to parse JSON.
String buildReadableReport(List<ReportDay> days) {
  final buffer = StringBuffer()
    ..writeln('GYM TRACKER — READABLE EXPORT')
    ..writeln(
      'Generated: ${DateFormat.yMMMd().add_jm().format(DateTime.now())}',
    )
    ..writeln();

  if (days.isEmpty) {
    buffer.writeln('No workouts or food logged yet.');
    return buffer.toString();
  }

  final sorted = [...days]..sort((a, b) => a.date.compareTo(b.date));
  for (final day in sorted) {
    if (day.sessions.isEmpty && day.foods.isEmpty) continue;
    buffer.writeln('=== ${DateFormat('EEEE, d MMMM y').format(day.date)} ===');
    for (final session in day.sessions) {
      _writeSession(buffer, session);
    }
    if (day.foods.isNotEmpty) _writeFoods(buffer, day.foods);
    buffer.writeln();
  }
  return buffer.toString();
}

void _writeSession(StringBuffer buffer, ReportSession session) {
  final parts = <String>[];
  if (session.endedAt != null) {
    parts.add(
      '${session.endedAt!.difference(session.startedAt).inMinutes} min',
    );
  }
  if (session.bodyweightSnapshot != null) {
    parts.add(
      'bodyweight ${_fmtNum(session.bodyweightSnapshot!)} '
      '${session.unit.name}',
    );
  }
  buffer.writeln('Workout${parts.isEmpty ? '' : ' (${parts.join(', ')})'}:');
  var totalVolume = 0.0;
  for (final ex in session.exercises) {
    final setDescriptions = ex.sets
        .map(
          (s) =>
              '${_fmtNum(s.weight)}${session.unit.name}×${s.reps}'
              '${s.isWarmup ? " (warm-up)" : ""}',
        )
        .join(', ');
    buffer.writeln('  - ${ex.name}: ${ex.sets.length} sets — $setDescriptions');
    for (final s in ex.sets) {
      if (!s.isWarmup) totalVolume += s.weight * s.reps;
    }
  }
  buffer.writeln(
    '  Total working volume: ${_fmtNum(totalVolume)} '
    '${session.unit.name}',
  );
}

void _writeFoods(StringBuffer buffer, List<ReportFoodEntry> foods) {
  buffer.writeln('Food:');
  var totalCalories = 0.0;
  var totalProtein = 0.0;
  var hasUnknown = false;
  for (final meal in MealType.values) {
    final entries = foods.where((f) => f.mealType == meal).toList();
    if (entries.isEmpty) continue;
    final desc = entries
        .map((f) {
          totalProtein += f.proteinG * f.quantity;
          if (f.calories == null) {
            hasUnknown = true;
            return '${_qtyLabel(f)} (calories unknown)';
          }
          final cals = f.calories! * f.quantity;
          totalCalories += cals;
          return '${_qtyLabel(f)} — ${_fmtNum(cals)} kcal';
        })
        .join(', ');
    buffer.writeln('  ${meal.label}: $desc');
  }
  buffer.writeln(
    '  Day total: ${_fmtNum(totalCalories)}'
    '${hasUnknown ? '+' : ''} kcal, ${_fmtNum(totalProtein)} g protein'
    '${hasUnknown ? ' (some items logged without calories)' : ''}',
  );
}

String _qtyLabel(ReportFoodEntry f) {
  final q = f.quantity == f.quantity.roundToDouble()
      ? f.quantity.toInt().toString()
      : f.quantity.toString();
  return '${f.foodName} ($q × ${f.servingLabel})';
}

String _fmtNum(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
