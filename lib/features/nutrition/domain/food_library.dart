import 'dart:convert';

import 'food_search.dart';

/// The bundled Indian food library (assets/food_db/foods.json, built by
/// tool/import_food_db.py) and the rules for importing it. Pure.
///
/// Import only ever ADDS foods, never changes an existing row. A library food
/// is skipped when anything you already have — your own foods, built-ins, or a
/// better-ranked library food — answers to the same name (spelling variants
/// and bracketed parts ignored). So: yours > built-in > IFCT > INDB > estimate.

class LibraryFood {
  const LibraryFood({
    required this.name,
    required this.aliases,
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.source,
  });

  factory LibraryFood.fromJson(Map<String, dynamic> j) => LibraryFood(
    name: j['n'] as String,
    aliases: [for (final a in (j['a'] as List? ?? const [])) a as String],
    kcal: (j['k'] as num).toDouble(),
    proteinG: (j['p'] as num).toDouble(),
    carbsG: (j['c'] as num).toDouble(),
    fatG: (j['f'] as num).toDouble(),
    source: j['s'] as String,
  );

  final String name;
  final List<String> aliases;

  /// Per 100 g.
  final double kcal;
  final double proteinG;
  final double carbsG;
  final double fatG;

  /// 'ifct2017', 'indb2025' or 'estimate'.
  final String source;

  FoodRank get rank => rankOf(isCustom: false, source: source);
}

List<LibraryFood> parseFoodLibrary(String json) => [
  for (final e in jsonDecode(json) as List)
    LibraryFood.fromJson(e as Map<String, dynamic>),
];

/// The names a food answers to, in canonical spelling: the full name, the
/// name without bracketed parts, and every alias.
Set<String> foodKeys(String name, Iterable<String> aliases) => {
  canonical(name),
  canonical(name.replaceAll(RegExp(r'\([^)]*\)'), ' ')),
  // Bracketed alternative names, e.g. "Vellayappam (Appam)" → "Appam".
  // Short generic words like "(dry)" are ignored.
  for (final m in RegExp(r'\(([^)]*)\)').allMatches(name))
    for (final part in m[1]!.split(RegExp(r'[/,]')))
      if (part.trim().length >= 5) canonical(part),
  for (final a in aliases) canonical(a),
}..remove('');

/// A food already in the app, for de-duplication.
typedef ExistingFood = ({String name, List<String> aliases, FoodRank rank});

class FoodImportPlan {
  const FoodImportPlan(this.toInsert, this.skipped);
  final List<LibraryFood> toInsert;

  /// Library foods not added, with why.
  final List<({LibraryFood food, String reason})> skipped;
}

/// Decides which library foods to add. Better-ranked library foods are
/// considered first, so a lower source can never take a name first.
FoodImportPlan planFoodImport({
  required List<ExistingFood> existing,
  required List<LibraryFood> library,
}) {
  final owner = <String, String>{}; // key → who has it (for the reason)
  for (final e in existing) {
    for (final k in foodKeys(e.name, e.aliases)) {
      owner.putIfAbsent(k, () => '"${e.name}" (${_label(e.rank)})');
    }
  }
  final ordered = [...library]
    ..sort((a, b) => b.rank.index.compareTo(a.rank.index));
  final toInsert = <LibraryFood>[];
  final skipped = <({LibraryFood food, String reason})>[];
  for (final f in ordered) {
    final keys = foodKeys(f.name, f.aliases);
    final clash = keys.map((k) => owner[k]).whereType<String>().firstOrNull;
    if (clash != null) {
      skipped.add((food: f, reason: 'you already have $clash'));
      continue;
    }
    toInsert.add(f);
    for (final k in keys) {
      owner[k] = '"${f.name}" (${_label(f.rank)})';
    }
  }
  return FoodImportPlan(toInsert, skipped);
}

String _label(FoodRank r) => switch (r) {
  FoodRank.yours => 'your food',
  FoodRank.builtIn => 'built-in',
  FoodRank.ifct2017 => 'IFCT 2017',
  FoodRank.indb2025 => 'INDB',
  FoodRank.estimate => 'estimate',
};

/// Short label for a food's source, shown in lists. Null for your own and
/// built-in foods.
String? sourceLabel(String? source) => switch (source) {
  null => null,
  'ifct2017' => 'IFCT 2017',
  'indb2025' => 'INDB',
  'estimate' => 'estimate',
  final s when s.startsWith('override:') => 'your edit',
  _ => null,
};
