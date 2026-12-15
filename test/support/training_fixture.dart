import 'dart:convert';

import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/training/domain/models.dart';

import 'real_backup.dart';

/// The user's real history as engine inputs.
class TrainingFixture {
  TrainingFixture(this.exercises, this.sessions);

  final Map<int, ExerciseInfo> exercises;

  /// Finished sessions only, oldest first.
  final List<SessionRecord> sessions;

  ExerciseInfo named(String name) =>
      exercises.values.firstWhere((e) => e.name == name);

  factory TrainingFixture.from(RealBackup backup) {
    final t = backup.readTables();
    List<Muscle> muscles(Object? json) => [
      for (final m in jsonDecode(json as String) as List)
        Muscle.values.byName(m as String),
    ];
    final exercises = {
      for (final e in t['exercises']!)
        e['id'] as int: ExerciseInfo(
          id: e['id'] as int,
          name: e['name'] as String,
          equipment: Equipment.values.byName(e['equipment'] as String),
          primaryMuscles: muscles(e['primary_muscles']),
          secondaryMuscles: muscles(e['secondary_muscles']),
          movementPattern: MovementPattern.values.byName(
            e['movement_pattern'] as String,
          ),
        ),
    };
    final setsByItem = <int, List<Map<String, Object?>>>{};
    for (final s in t['sets']!) {
      setsByItem.putIfAbsent(s['session_item_id'] as int, () => []).add(s);
    }
    final itemsBySession = <int, List<Map<String, Object?>>>{};
    for (final i in t['session_items']!) {
      itemsBySession.putIfAbsent(i['session_id'] as int, () => []).add(i);
    }
    DateTime at(Object? secs) =>
        DateTime.fromMillisecondsSinceEpoch((secs as int) * 1000);

    final sessions = <SessionRecord>[];
    for (final s in t['sessions']!) {
      if (s['ended_at'] == null) continue;
      final items = [...?itemsBySession[s['id']]]
        ..sort(
          (a, b) =>
              (a['order_index'] as int).compareTo(b['order_index'] as int),
        );
      sessions.add(
        SessionRecord(
          id: s['id'] as int,
          date: at(s['started_at']),
          exercises: [
            for (final i in items)
              ExercisePerformance(
                exerciseId: i['exercise_id'] as int,
                sets: [
                  for (final st
                      in ([...?setsByItem[i['id']]]..sort(
                        (a, b) => (a['set_number'] as int).compareTo(
                          b['set_number'] as int,
                        ),
                      )))
                    SetRecord(
                      (st['weight'] as num).toDouble(),
                      st['reps'] as int,
                      isWarmup: st['is_warmup'] == 1,
                    ),
                ],
              ),
          ],
        ),
      );
    }
    sessions.sort((a, b) => a.date.compareTo(b.date));
    return TrainingFixture(exercises, sessions);
  }
}
