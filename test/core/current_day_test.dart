import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/utils/current_day.dart';
import 'package:gym_tracker/features/nutrition/data/diary_repository.dart';
import 'package:gym_tracker/features/nutrition/domain/diary_entry_view.dart';
import 'package:gym_tracker/features/nutrition/presentation/nutrition_providers.dart';

/// A day we can move forward by hand (instead of waiting for midnight).
class _ManualDay extends CurrentDayController {
  @override
  DateTime build() => DateTime(2026, 11, 20);

  void set(DateTime day) => state = day;
}

/// Records which day each "entries for day" query asked for.
class _RecordingDiary implements DiaryRepository {
  final asked = <DateTime>[];

  @override
  Stream<List<DiaryEntryView>> watchEntriesForDay(DateTime day) {
    asked.add(day);
    return Stream.value(const []);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Bug 2: "today" screens kept showing yesterday after midnight.
void main() {
  late ProviderContainer c;
  late _RecordingDiary diary;

  setUp(() {
    diary = _RecordingDiary();
    c = ProviderContainer(
      overrides: [
        currentDayProvider.overrideWith(_ManualDay.new),
        diaryRepositoryProvider.overrideWithValue(diary),
      ],
    );
  });
  tearDown(() => c.dispose());

  void nextDay() => (c.read(currentDayProvider.notifier) as _ManualDay).set(
    DateTime(2026, 11, 21),
  );

  test('Today food card follows the date after midnight', () async {
    c.listen(todayEntriesProvider, (_, _) {});
    c.listen(yesterdayEntriesProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
    expect(
      diary.asked,
      containsAll([DateTime(2026, 11, 20), DateTime(2026, 11, 19)]),
    );

    diary.asked.clear();
    nextDay();
    c.read(todayEntriesProvider);
    c.read(yesterdayEntriesProvider);
    await Future<void>.delayed(Duration.zero);
    expect(
      diary.asked,
      containsAll([DateTime(2026, 11, 21), DateTime(2026, 11, 20)]),
    );
  });

  test('the diary opens on the new today after midnight', () {
    c.listen(selectedDiaryDateProvider, (_, _) {});
    expect(c.read(selectedDiaryDateProvider), DateTime(2026, 11, 20));
    nextDay();
    expect(c.read(selectedDiaryDateProvider), DateTime(2026, 11, 21));
  });

  test('refresh() on the real controller is a no-op within the same day', () {
    final real = ProviderContainer();
    addTearDown(real.dispose);
    final before = real.read(currentDayProvider);
    var notified = 0;
    real.listen(currentDayProvider, (_, _) => notified++);
    real.read(currentDayProvider.notifier).refresh();
    expect(real.read(currentDayProvider), before);
    expect(notified, 0);
  });
}
