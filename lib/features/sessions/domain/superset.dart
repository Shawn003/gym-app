/// Supersets: exercises done back-to-back as one round, resting only after
/// the last one.
///
/// Stored as a nullable group number per item (workout or routine). A
/// superset is a RUN of consecutive items (in display order) that share the
/// same non-null number. A group number on a lone item — e.g. after its
/// partner was removed or dragged away — simply means "on its own", so the
/// rules here never depend on the stored data being tidy.
library;

/// Where one item sits in its superset.
class SupersetSlot {
  const SupersetSlot({
    required this.letter,
    required this.position,
    required this.size,
  });

  /// "A" for the first superset in the list, "B" for the second, …
  final String letter;

  /// 0-based position within the superset.
  final int position;

  /// How many exercises are in this superset (always ≥ 2).
  final int size;

  bool get isFirst => position == 0;
  bool get isLast => position == size - 1;

  /// e.g. "A1", "A2".
  String get label => '$letter${position + 1}';
}

String _letter(int i) {
  const abc = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  return i < abc.length ? abc[i] : 'S${i + 1}';
}

/// One entry per item in [groups] (in display order): its superset slot, or
/// null when the item is done on its own.
List<SupersetSlot?> supersetSlots(List<int?> groups) {
  final out = List<SupersetSlot?>.filled(groups.length, null);
  var letters = 0;
  var i = 0;
  while (i < groups.length) {
    final g = groups[i];
    var end = i + 1;
    if (g != null) {
      while (end < groups.length && groups[end] == g) {
        end++;
      }
    }
    final size = end - i;
    if (size >= 2) {
      final letter = _letter(letters++);
      for (var k = i; k < end; k++) {
        out[k] = SupersetSlot(letter: letter, position: k - i, size: size);
      }
    }
    i = end;
  }
  return out;
}

/// New group numbers after linking item [index] with the item after it.
/// Joins whatever supersets either of them is already in. Returns [groups]
/// unchanged if there's no next item.
List<int?> linkWithNext(List<int?> groups, int index) {
  if (index < 0 || index + 1 >= groups.length) return List.of(groups);
  final slots = supersetSlots(groups);
  final out = List<int?>.of(groups);

  // The run each side currently belongs to (just itself if solo).
  (int, int) runOf(int i) {
    final s = slots[i];
    if (s == null) return (i, i);
    return (i - s.position, i - s.position + s.size - 1);
  }

  final (start, _) = runOf(index);
  final (_, end) = runOf(index + 1);
  final used = groups.whereType<int>();
  final g = groups[index] != null && slots[index] != null
      ? groups[index]!
      : (used.isEmpty ? 1 : used.reduce((a, b) => a > b ? a : b) + 1);
  for (var k = start; k <= end; k++) {
    out[k] = g;
  }
  return out;
}

/// New group numbers after taking item [index] out of its superset. If that
/// leaves a partner on its own, the partner becomes solo too. Splitting the
/// middle of a 3+ superset keeps the two outer parts as separate supersets.
List<int?> unlink(List<int?> groups, int index) {
  if (index < 0 || index >= groups.length) return List.of(groups);
  final out = List<int?>.of(groups);
  out[index] = null;
  final slots = supersetSlots(groups);
  final s = slots[index];
  if (s == null) return out;
  final start = index - s.position;
  final end = start + s.size - 1;

  // Items after the removed one get a fresh number so the part before and
  // the part after don't merge into one superset if they become adjacent.
  final used = groups.whereType<int>();
  final fresh = (used.isEmpty ? 0 : used.reduce((a, b) => a > b ? a : b)) + 1;
  for (var k = index + 1; k <= end; k++) {
    out[k] = fresh;
  }
  // A part left with one exercise is no longer a superset.
  if (index - start == 1) out[start] = null;
  if (end - index == 1) out[end] = null;
  return out;
}
