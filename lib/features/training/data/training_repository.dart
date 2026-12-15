import 'package:drift/drift.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import '../domain/models.dart';
import '../domain/program_templates.dart';
import '../domain/routine_drafter.dart';

/// Builds the recommendation engine's pure inputs from the database, and
/// saves routine/rotation/settings changes.
class TrainingRepository {
  TrainingRepository(this._db);

  final AppDatabase _db;

  /// Every finished workout with its exercises and sets, oldest first.
  Stream<List<SessionRecord>> watchCompletedRecords() {
    return _db
        .customSelect(
          'SELECT s.id AS sid, s.started_at, s.template_id, '
          'si.id AS iid, si.exercise_id, '
          'st.weight, st.reps, st.is_warmup '
          'FROM sessions s '
          'JOIN session_items si ON si.session_id = s.id '
          'LEFT JOIN sets st ON st.session_item_id = si.id '
          'WHERE s.ended_at IS NOT NULL '
          'ORDER BY s.started_at, si.order_index, si.id, st.set_number',
          readsFrom: {_db.sessions, _db.sessionItems, _db.sets},
        )
        .watch()
        .map(_group);
  }

  List<SessionRecord> _group(List<QueryRow> rows) {
    final sessions = <int, ({DateTime date, int? templateId})>{};
    final items = <int, List<int>>{}; // session → item ids, in order
    final itemExercise = <int, int>{};
    final itemSets = <int, List<SetRecord>>{};
    for (final r in rows) {
      final sid = r.read<int>('sid');
      final iid = r.read<int>('iid');
      sessions.putIfAbsent(
        sid,
        () => (
          date: r.read<DateTime>('started_at'),
          templateId: r.readNullable<int>('template_id'),
        ),
      );
      final list = items.putIfAbsent(sid, () => []);
      if (!list.contains(iid)) list.add(iid);
      itemExercise[iid] = r.read<int>('exercise_id');
      final sets = itemSets.putIfAbsent(iid, () => []);
      final reps = r.readNullable<int>('reps');
      if (reps != null) {
        sets.add(
          SetRecord(
            r.read<double>('weight'),
            reps,
            isWarmup: r.read<bool>('is_warmup'),
          ),
        );
      }
    }
    return [
      for (final MapEntry(key: sid, value: s) in sessions.entries)
        SessionRecord(
          id: sid,
          date: s.date,
          templateId: s.templateId,
          exercises: [
            for (final iid in items[sid]!)
              ExercisePerformance(
                exerciseId: itemExercise[iid]!,
                sets: itemSets[iid]!,
              ),
          ],
        ),
    ];
  }

  /// Every routine with its items, in rotation order then name.
  Stream<List<RoutinePlan>> watchRoutinePlans() {
    final query =
        _db.select(_db.templates).join([
          leftOuterJoin(
            _db.templateItems,
            _db.templateItems.templateId.equalsExp(_db.templates.id),
          ),
        ])..orderBy([
          OrderingTerm(expression: _db.templates.id),
          OrderingTerm(expression: _db.templateItems.orderIndex),
        ]);
    return query.watch().map((rows) {
      final templates = <int, Template>{};
      final items = <int, List<RoutineItemPlan>>{};
      for (final r in rows) {
        final t = r.readTable(_db.templates);
        templates[t.id] = t;
        final list = items.putIfAbsent(t.id, () => []);
        final i = r.readTableOrNull(_db.templateItems);
        if (i != null) {
          list.add(
            RoutineItemPlan(
              exerciseId: i.exerciseId,
              targetSets: i.targetSets,
              repMin: i.repMin,
              repMax: i.repMax,
              restSec: i.restSec,
              incrementKg: i.incrementKg,
              alternatives: parseAlternatives(i.alternatives),
              supersetGroup: i.supersetGroup,
            ),
          );
        }
      }
      final plans =
          [
            for (final t in templates.values)
              RoutinePlan(
                id: t.id,
                name: t.name,
                rotationIndex: t.rotationIndex,
                items: items[t.id]!,
              ),
          ]..sort((a, b) {
            final ra = a.rotationIndex ?? 1 << 20,
                rb = b.rotationIndex ?? 1 << 20;
            return ra != rb ? ra.compareTo(rb) : a.name.compareTo(b.name);
          });
      return plans;
    });
  }

  /// Saves drafted routines as real routines, appended to the rotation in
  /// draft order. Returns the new routine ids.
  Future<List<int>> saveDrafts(
    List<DraftRoutine> drafts, {
    Map<SplitDay, Set<int>>? excluded,
  }) {
    return _db.transaction(() async {
      final maxRot = _db.templates.rotationIndex.max();
      final row = await (_db.selectOnly(
        _db.templates,
      )..addColumns([maxRot])).getSingleOrNull();
      var rotation = (row?.read(maxRot) ?? -1) + 1;
      final ids = <int>[];
      for (final d in drafts) {
        final items = [
          for (final i in d.items)
            if (!(excluded?[d.day]?.contains(i.exercise.id) ?? false)) i,
        ];
        if (items.isEmpty) continue;
        final id = await _db
            .into(_db.templates)
            .insert(
              TemplatesCompanion.insert(
                name: d.day.title,
                splitType: SplitType.ppl,
                rotationIndex: Value(rotation++),
              ),
            );
        for (var k = 0; k < items.length; k++) {
          final i = items[k];
          await _db
              .into(_db.templateItems)
              .insert(
                TemplateItemsCompanion.insert(
                  templateId: id,
                  exerciseId: i.exercise.id,
                  orderIndex: k,
                  targetSets: Value(i.targetSets),
                  targetReps: Value(i.repMax),
                  repMin: Value(i.repMin),
                  repMax: Value(i.repMax),
                  restSec: Value(i.restSec),
                ),
              );
        }
        ids.add(id);
      }
      return ids;
    });
  }

  /// Makes [program] your rotation: creates one routine per day (in order)
  /// and takes any previous routines OUT of the rotation — they're kept, not
  /// deleted, and logged history is untouched.
  ///
  /// [resolve] turns an exercise name into an exercise id: your existing
  /// exercise of that name (so your past numbers drive its targets), or a
  /// picture-library entry saved as a new exercise. Names it can't resolve
  /// are skipped. Returns the new routine ids.
  Future<List<int>> applyProgram(
    ProgramTemplate program, {
    required Future<int?> Function(String name) resolve,
  }) async {
    // Resolve everything first (this may create exercise rows).
    final ids = <String, int?>{};
    for (final d in program.days) {
      for (final s in d.slots) {
        for (final name in s.options) {
          ids[name] ??= await resolve(name);
        }
      }
    }
    return _db.transaction(() async {
      await _db
          .update(_db.templates)
          .write(const TemplatesCompanion(rotationIndex: Value(null)));
      final created = <int>[];
      for (var d = 0; d < program.days.length; d++) {
        final day = program.days[d];
        final id = await _db
            .into(_db.templates)
            .insert(
              TemplatesCompanion.insert(
                name: day.name,
                splitType: program.splitType,
                rotationIndex: Value(d),
              ),
            );
        var order = 0;
        for (final slot in day.slots) {
          final options = <int>{for (final n in slot.options) ?ids[n]}.toList();
          if (options.isEmpty) continue;
          await _db
              .into(_db.templateItems)
              .insert(
                TemplateItemsCompanion.insert(
                  templateId: id,
                  exerciseId: options.first,
                  orderIndex: order++,
                  targetSets: Value(slot.sets),
                  targetReps: Value(slot.repMax),
                  repMin: Value(slot.repMin),
                  repMax: Value(slot.repMax),
                  restSec: Value(slot.restSec),
                  alternatives: Value(
                    options.length > 1 ? options.skip(1).join(',') : null,
                  ),
                ),
              );
        }
        created.add(id);
      }
      return created;
    });
  }

  /// Sets the rotation: [ordered] routine ids in order; all others leave it.
  Future<void> setRotation(List<int> ordered) {
    return _db.transaction(() async {
      await _db
          .update(_db.templates)
          .write(const TemplatesCompanion(rotationIndex: Value(null)));
      for (var i = 0; i < ordered.length; i++) {
        await (_db.update(_db.templates)..where((t) => t.id.equals(ordered[i])))
            .write(TemplatesCompanion(rotationIndex: Value(i)));
      }
    });
  }

  Future<void> saveSettings({
    TrainingPhase? phase,
    double? incUpperCompound,
    double? incLowerCompound,
    double? incDumbbell,
    double? incIsolation,
  }) async {
    final existing = await (_db.select(
      _db.profiles,
    )..limit(1)).getSingleOrNull();
    final c = ProfilesCompanion(
      trainingPhase: phase == null ? const Value.absent() : Value(phase),
      incUpperCompound: _v(incUpperCompound),
      incLowerCompound: _v(incLowerCompound),
      incDumbbell: _v(incDumbbell),
      incIsolation: _v(incIsolation),
      updatedAt: Value(DateTime.now()),
    );
    if (existing == null) {
      await _db.into(_db.profiles).insert(c);
    } else {
      await (_db.update(
        _db.profiles,
      )..where((t) => t.id.equals(existing.id))).write(c);
    }
  }

  Future<void> saveNutritionSettings({
    double? proteinPerKg,
    double? targetLossPct,
  }) async {
    final existing = await (_db.select(
      _db.profiles,
    )..limit(1)).getSingleOrNull();
    final c = ProfilesCompanion(
      proteinPerKg: _v(proteinPerKg),
      targetLossPct: _v(targetLossPct),
      updatedAt: Value(DateTime.now()),
    );
    if (existing == null) {
      await _db.into(_db.profiles).insert(c);
    } else {
      await (_db.update(
        _db.profiles,
      )..where((t) => t.id.equals(existing.id))).write(c);
    }
  }

  Value<double> _v(double? x) => x == null ? const Value.absent() : Value(x);
}

/// The phase to use when the user hasn't picked one: from their goal.
TrainingPhase phaseFor(Profile? p) =>
    p?.trainingPhase ??
    switch (p?.goal) {
      Goal.hypertrophy => TrainingPhase.gain,
      Goal.fatLoss || null => TrainingPhase.fatLoss,
      _ => TrainingPhase.maintain,
    };

ProgressionSettings settingsFrom(Profile? p) => ProgressionSettings(
  incUpperCompound: p?.incUpperCompound ?? 2.5,
  incLowerCompound: p?.incLowerCompound ?? 5,
  incDumbbell: p?.incDumbbell ?? 2,
  incIsolation: p?.incIsolation ?? 2,
  phase: phaseFor(p),
);

ExerciseInfo exerciseInfoOf(Exercise e) => ExerciseInfo(
  id: e.id,
  name: e.name,
  equipment: e.equipment,
  primaryMuscles: e.primaryMuscles,
  secondaryMuscles: e.secondaryMuscles,
  movementPattern: e.movementPattern,
  mechanic: e.mechanic,
);

/// "12,45" → [12, 45]. Ignores junk.
List<int> parseAlternatives(String? raw) => [
  for (final p in (raw ?? '').split(',')) ?int.tryParse(p.trim()),
];
