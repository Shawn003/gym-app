import '../../../core/database/database.dart';

/// A logged food entry joined with its food details.
class DiaryEntryView {
  const DiaryEntryView({required this.entry, required this.food});

  final FoodEntry entry;
  final Food food;
}
