import 'package:drift/drift.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import '../domain/diary_entry_view.dart';

/// Data-layer access to the food diary ([FoodEntries] joined with [Foods]).
/// Mirrors `SessionRepository.watchItems`.
class DiaryRepository {
  DiaryRepository(this._db);

  final AppDatabase _db;

  /// Logged entries for the calendar day containing [day], joined with food
  /// details, oldest first.
  Stream<List<DiaryEntryView>> watchEntriesForDay(DateTime day) {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));
    final query =
        _db.select(_db.foodEntries).join([
            innerJoin(
              _db.foods,
              _db.foods.id.equalsExp(_db.foodEntries.foodId),
            ),
          ])
          ..where(
            _db.foodEntries.date.isBiggerOrEqualValue(start) &
                _db.foodEntries.date.isSmallerThanValue(end),
          )
          ..orderBy([OrderingTerm(expression: _db.foodEntries.createdAt)]);
    return query.watch().map(
      (rows) => rows
          .map(
            (r) => DiaryEntryView(
              entry: r.readTable(_db.foodEntries),
              food: r.readTable(_db.foods),
            ),
          )
          .toList(),
    );
  }

  /// Logs [quantity] units of [foodId]'s serving under [mealType] on [date].
  Future<int> addEntry({
    required DateTime date,
    required int foodId,
    required double quantity,
    required MealType mealType,
  }) {
    final day = DateTime(date.year, date.month, date.day);
    return _db
        .into(_db.foodEntries)
        .insert(
          FoodEntriesCompanion.insert(
            date: day,
            foodId: foodId,
            quantity: Value(quantity),
            mealType: mealType,
          ),
        );
  }

  Future<void> updateQuantity(int entryId, double quantity) =>
      (_db.update(_db.foodEntries)..where((t) => t.id.equals(entryId))).write(
        FoodEntriesCompanion(
          quantity: Value(quantity),
          updatedAt: Value(DateTime.now()),
        ),
      );

  /// Foods logged in the last [days] days (hidden quick-adds excluded), with
  /// how often and when last — for the "Recent" and "Frequent" chips.
  Stream<List<({Food food, int count, DateTime lastUsed, double lastQuantity})>>
  watchFoodUsage({int days = 14}) {
    final since = DateTime.now().subtract(Duration(days: days));
    final query =
        _db.select(_db.foodEntries).join([
            innerJoin(
              _db.foods,
              _db.foods.id.equalsExp(_db.foodEntries.foodId),
            ),
          ])
          ..where(
            _db.foodEntries.date.isBiggerOrEqualValue(since) &
                _db.foods.isHidden.equals(false),
          )
          ..orderBy([OrderingTerm(expression: _db.foodEntries.createdAt)]);
    return query.watch().map((rows) {
      final out =
          <
            int,
            ({Food food, int count, DateTime lastUsed, double lastQuantity})
          >{};
      for (final r in rows) {
        final f = r.readTable(_db.foods);
        final e = r.readTable(_db.foodEntries);
        final prev = out[f.id];
        out[f.id] = (
          food: f,
          count: (prev?.count ?? 0) + 1,
          lastUsed: e.createdAt,
          lastQuantity: e.quantity,
        );
      }
      return out.values.toList();
    });
  }

  /// Copies every entry of [meal] on [from] to [to]. Returns how many.
  Future<int> copyMeal({
    required DateTime from,
    required DateTime to,
    required MealType meal,
  }) async {
    final start = DateTime(from.year, from.month, from.day);
    final end = start.add(const Duration(days: 1));
    final entries =
        await (_db.select(_db.foodEntries)..where(
              (t) =>
                  t.date.isBiggerOrEqualValue(start) &
                  t.date.isSmallerThanValue(end) &
                  t.mealType.equalsValue(meal),
            ))
            .get();
    for (final e in entries) {
      await addEntry(
        date: to,
        foodId: e.foodId,
        quantity: e.quantity,
        mealType: meal,
      );
    }
    return entries.length;
  }

  /// Logs just calories (+ protein) — stored as a hidden one-off food so it
  /// never clutters food search.
  Future<int> quickAdd({
    required DateTime date,
    required MealType mealType,
    required double calories,
    double proteinG = 0,
    String? label,
  }) {
    return _db.transaction(() async {
      final foodId = await _db
          .into(_db.foods)
          .insert(
            FoodsCompanion.insert(
              name: (label == null || label.trim().isEmpty)
                  ? 'Quick add'
                  : label.trim(),
              servingLabel: 'entry',
              calories: Value(calories),
              proteinG: Value(proteinG),
              isCustom: const Value(true),
              isHidden: const Value(true),
            ),
          );
      return addEntry(
        date: date,
        foodId: foodId,
        quantity: 1,
        mealType: mealType,
      );
    });
  }

  /// Total calories and protein per day, plus whether every food that day had
  /// known calories — the intake series for the adaptive calorie target.
  Stream<
    List<({DateTime day, double calories, double proteinG, bool complete})>
  >
  watchDailyTotals({int days = 42}) {
    final since = DateTime.now().subtract(Duration(days: days));
    final query = _db.select(_db.foodEntries).join([
      innerJoin(_db.foods, _db.foods.id.equalsExp(_db.foodEntries.foodId)),
    ])..where(_db.foodEntries.date.isBiggerOrEqualValue(since));
    return query.watch().map((rows) {
      final byDay =
          <DateTime, ({double calories, double proteinG, bool complete})>{};
      for (final r in rows) {
        final f = r.readTable(_db.foods);
        final e = r.readTable(_db.foodEntries);
        final d = DateTime(e.date.year, e.date.month, e.date.day);
        final cur = byDay[d] ?? (calories: 0.0, proteinG: 0.0, complete: true);
        byDay[d] = (
          calories: cur.calories + (f.calories ?? 0) * e.quantity,
          proteinG: cur.proteinG + f.proteinG * e.quantity,
          complete: cur.complete && f.calories != null,
        );
      }
      final keys = byDay.keys.toList()..sort();
      return [
        for (final k in keys)
          (
            day: k,
            calories: byDay[k]!.calories,
            proteinG: byDay[k]!.proteinG,
            complete: byDay[k]!.complete,
          ),
      ];
    });
  }

  Future<int> deleteEntry(int id) =>
      (_db.delete(_db.foodEntries)..where((t) => t.id.equals(id))).go();
}
