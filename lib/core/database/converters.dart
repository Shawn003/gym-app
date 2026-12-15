import 'dart:convert';

import 'package:drift/drift.dart';

import 'enums.dart';

/// Stores a `List<Muscle>` as a JSON array of enum names, e.g. `["chest","triceps"]`.
///
/// Name-based (not index-based) so reordering the [Muscle] enum never corrupts
/// previously stored rows.
class MuscleListConverter extends TypeConverter<List<Muscle>, String> {
  const MuscleListConverter();

  @override
  List<Muscle> fromSql(String fromDb) {
    if (fromDb.isEmpty) return const [];
    final decoded = jsonDecode(fromDb);
    if (decoded is! List) return const [];
    return decoded
        .whereType<String>()
        .map((name) => Muscle.values.asNameMap()[name])
        .whereType<Muscle>()
        .toList(growable: false);
  }

  @override
  String toSql(List<Muscle> value) =>
      jsonEncode(value.map((m) => m.name).toList(growable: false));
}
