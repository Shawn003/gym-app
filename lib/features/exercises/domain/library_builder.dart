import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import 'dataset_exercise.dart';
import 'dataset_matcher.dart';
import 'library_entry.dart';

/// The full library: every saved exercise (with its linked dataset entry, if
/// any) plus every training dataset entry no saved exercise is linked to.
/// Alphabetical. Pure.
List<LibraryEntry> buildLibrary(
  List<Exercise> saved,
  List<DatasetExercise> training,
) {
  final byId = {for (final d in training) d.id: d};
  final linkedIds = <String>{};
  final entries = <LibraryEntry>[];
  for (final ex in saved) {
    final d = linkedDataset(ex, byId);
    if (d != null) linkedIds.add(d.id);
    entries.add(LibraryEntry.saved(ex, dataset: d));
  }
  for (final d in training) {
    if (!linkedIds.contains(d.id)) entries.add(LibraryEntry.unsaved(d));
  }
  entries.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  return entries;
}

/// The dataset entry an exercise row is linked to, if the link is live.
DatasetExercise? linkedDataset(Exercise ex, Map<String, DatasetExercise> byId) {
  final id = ex.datasetId;
  if (id == null) return null;
  if (ex.linkStatus != LinkStatus.auto &&
      ex.linkStatus != LinkStatus.confirmed) {
    return null;
  }
  return byId[id];
}

/// An exercise the user should look at in the review screen.
class ReviewItem {
  const ReviewItem({
    required this.exercise,
    required this.timesUsed,
    this.linked,
    this.match,
  });

  final Exercise exercise;

  /// How many workouts/routines it appears in — busiest first.
  final int timesUsed;

  /// For auto-linked items: the entry it was linked to.
  final DatasetExercise? linked;

  /// For unlinked items: ranked suggestions.
  final ExerciseMatch? match;
}

class ReviewQueue {
  const ReviewQueue({required this.needsChoice, required this.autoLinked});

  /// Unlinked exercises with history (or custom ones): the user must pick.
  final List<ReviewItem> needsChoice;

  /// Linked automatically and used in your history: confirm or change.
  final List<ReviewItem> autoLinked;

  bool get isEmpty => needsChoice.isEmpty && autoLinked.isEmpty;
  int get count => needsChoice.length + autoLinked.length;
}

/// Builds the review screen's two lists. Only exercises that matter are
/// included: ones with history or that the user created. Unused built-ins
/// without a confident match simply stay unlinked (no pictures) — they're not
/// worth the user's time. Pure.
ReviewQueue buildReviewQueue({
  required List<Exercise> saved,
  required Map<int, int> usage,
  required List<DatasetExercise> training,
}) {
  final byId = {for (final d in training) d.id: d};
  final needsChoice = <ReviewItem>[];
  final autoLinked = <ReviewItem>[];
  for (final ex in saved) {
    final used = usage[ex.id] ?? 0;
    switch (ex.linkStatus) {
      case LinkStatus.unlinked when used > 0 || ex.isCustom:
        needsChoice.add(
          ReviewItem(
            exercise: ex,
            timesUsed: used,
            match: matchExercise(
              name: ex.name,
              equipment: ex.equipment,
              primaryMuscles: ex.primaryMuscles,
              dataset: training,
            ),
          ),
        );
      case LinkStatus.auto when used > 0:
        autoLinked.add(
          ReviewItem(
            exercise: ex,
            timesUsed: used,
            linked: linkedDataset(ex, byId),
          ),
        );
      default:
        break;
    }
  }
  int busiestFirst(ReviewItem a, ReviewItem b) {
    final byUse = b.timesUsed.compareTo(a.timesUsed);
    return byUse != 0 ? byUse : a.exercise.name.compareTo(b.exercise.name);
  }

  needsChoice.sort(busiestFirst);
  autoLinked.sort(busiestFirst);
  return ReviewQueue(needsChoice: needsChoice, autoLinked: autoLinked);
}
