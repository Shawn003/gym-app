import 'package:drift/drift.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import '../../training/data/training_repository.dart';
import '../../training/domain/program_templates.dart';

/// First-run welcome: who should see it, and finishing it.
///
/// A BRAND-NEW user has no workouts, no routines and no profile row. Anyone
/// else (every existing user) never sees the welcome, and [complete] refuses
/// to touch their data.
class OnboardingRepository {
  OnboardingRepository(this._db);

  final AppDatabase _db;

  static const _freshSql =
      'SELECT (NOT EXISTS (SELECT 1 FROM sessions) '
      'AND NOT EXISTS (SELECT 1 FROM templates) '
      'AND NOT EXISTS (SELECT 1 FROM profiles)) AS fresh';

  Selectable<bool> _fresh() => _db
      .customSelect(
        _freshSql,
        readsFrom: {_db.sessions, _db.templates, _db.profiles},
      )
      .map((r) => r.read<int>('fresh') == 1);

  Stream<bool> watchIsNewUser() => _fresh().watchSingle();

  Future<bool> isNewUser() => _fresh().getSingle();

  /// Finishes the welcome. With a [plan], creates its routines as your
  /// rotation (via [TrainingRepository.applyProgram]); without one (Skip),
  /// creates nothing but the profile row. Either way a profile row now
  /// exists, so the welcome never shows again.
  ///
  /// Only ever INSERTS, and only for a brand-new user: returns false and
  /// changes nothing otherwise.
  Future<bool> complete({
    Goal? goal,
    TrainingPhase? phase,
    Experience? experience,
    ProgramTemplate? plan,
    Future<int?> Function(String name)? resolve,
  }) async {
    if (!await isNewUser()) return false;
    if (plan != null) {
      await TrainingRepository(
        _db,
      ).applyProgram(plan, resolve: resolve ?? (_) async => null);
    }
    await _db
        .into(_db.profiles)
        .insert(
          ProfilesCompanion(
            goal: Value(goal),
            experience: Value(experience),
            trainingPhase: Value(phase),
            updatedAt: Value(DateTime.now()),
          ),
        );
    return true;
  }
}
