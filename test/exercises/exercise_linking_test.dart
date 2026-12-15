@Tags(['real-data'])
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/database/database.dart';
import 'package:gym_tracker/core/database/enums.dart';
import 'package:gym_tracker/features/backup/data/backup_service.dart';
import 'package:gym_tracker/features/exercises/data/exercise_link_service.dart';
import 'package:gym_tracker/features/exercises/domain/library_builder.dart';
import 'package:gym_tracker/features/exercises/domain/library_entry.dart';

import '../support/dataset.dart';
import '../support/real_backup.dart';

void main() {
  final training = loadBundledDataset().where((d) => d.isTraining).toList();
  late AppDatabase db;
  late ExerciseLinkService links;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    links = ExerciseLinkService(db);
    await BackupService(db).importJson(realBackups.last.readJson());
  });
  tearDown(() => db.close());

  Future<Map<int, int>> usage() async => {
    for (final r
        in await db
            .customSelect(
              'SELECT exercise_id, COUNT(*) n FROM session_items '
              'GROUP BY exercise_id',
            )
            .get())
      r.read<int>('exercise_id'): r.read<int>('n'),
  };

  Future<List<Exercise>> exercises() => db.select(db.exercises).get();

  test('auto-linking never touches logged history', () async {
    final history = {
      for (final t in ['sessions', 'session_items', 'sets'])
        t: [
          for (final r in await db.customSelect('SELECT * FROM $t').get())
            r.data,
        ],
    };

    final linked = await links.autoLink(training);
    expect(linked, greaterThan(70));

    await expectRowsPreserved(db, history);
  });

  test('custom exercises are never auto-linked', () async {
    await links.autoLink(training);
    final custom = (await exercises()).where((e) => e.isCustom).toList();
    expect(custom, isNotEmpty);
    for (final e in custom) {
      expect(e.linkStatus, LinkStatus.unlinked, reason: e.name);
      expect(e.datasetId, isNull, reason: e.name);
    }
  });

  test('linking fills compound/isolation when unknown', () async {
    await links.autoLink(training);
    final ext = (await exercises()).firstWhere(
      (e) => e.name == 'Leg Extension',
    );
    expect(ext.linkStatus, LinkStatus.auto);
    expect(ext.mechanic, Mechanic.isolation);
  });

  test('review queue: your custom + unsure exercises, busiest first', () async {
    await links.autoLink(training);
    final queue = buildReviewQueue(
      saved: await exercises(),
      usage: await usage(),
      training: training,
    );

    final needs = queue.needsChoice.map((i) => i.exercise.name).toList();
    expect(needs.first, 'Cable Kickback Triceps'); // custom, used 17×
    expect(
      needs,
      containsAll(['Belt Squat', 'Independent Row', 'Military Press']),
    );
    for (final i in queue.needsChoice) {
      expect(i.timesUsed > 0 || i.exercise.isCustom, isTrue);
    }
    // Auto-linked lifts with history are listed for a one-tap confirm.
    expect(
      queue.autoLinked.map((i) => i.exercise.name),
      contains('Triceps Pushdown'),
    );
  });

  test('confirm, confirm-all and no-match clear the queue', () async {
    await links.autoLink(training);
    var all = await exercises();
    var queue = buildReviewQueue(
      saved: all,
      usage: await usage(),
      training: training,
    );

    for (final item in queue.needsChoice) {
      final best = item.match?.best;
      if (best != null && item.exercise.name != 'Independent Row') {
        await links.confirm(item.exercise, best);
      } else {
        await links.markNoMatch(item.exercise);
      }
    }
    await links.confirmAuto(queue.autoLinked.map((i) => i.exercise.id));

    all = await exercises();
    queue = buildReviewQueue(
      saved: all,
      usage: await usage(),
      training: training,
    );
    expect(queue.isEmpty, isTrue);
    expect(
      all.firstWhere((e) => e.name == 'Independent Row').linkStatus,
      LinkStatus.noMatch,
    );
    // A second auto-link pass leaves the user's decisions alone.
    expect(await links.autoLink(training), 0);
  });

  test('using a dataset entry saves it once, then reuses it', () async {
    final d = training.firstWhere((d) => d.name == 'Zercher Squats');
    final before = (await exercises()).length;
    final id1 = await links.exerciseIdFor(LibraryEntry.unsaved(d));
    final id2 = await links.ensureExercise(d);
    expect(id2, id1);
    expect((await exercises()).length, before + 1);

    final row = (await exercises()).firstWhere((e) => e.id == id1);
    expect(row.datasetId, d.id);
    expect(row.linkStatus, LinkStatus.confirmed);
    expect(row.isCustom, isFalse);
    expect(row.primaryMuscles, contains(Muscle.quads));
  });

  test('library lists each linked dataset entry once', () async {
    await links.autoLink(training);
    final entries = buildLibrary(await exercises(), training);
    final datasetIds = [
      for (final e in entries)
        if (e.dataset != null) e.dataset!.id,
    ];
    expect(datasetIds.toSet().length, datasetIds.length);
    // Triceps Pushdown appears once — as your saved exercise, with pictures.
    final pushdowns = entries
        .where((e) => e.dataset?.name == 'Triceps Pushdown')
        .toList();
    expect(pushdowns.single.isSaved, isTrue);
    expect(pushdowns.single.thumbnail, isNotNull);
  });

  test('link decisions survive backup export → import', () async {
    await links.autoLink(training);
    final backup = BackupService(db);
    final json = await backup.exportJson();
    await backup.importJson(json);
    final pushdown = (await exercises()).firstWhere(
      (e) => e.name == 'Triceps Pushdown',
    );
    expect(pushdown.linkStatus, LinkStatus.auto);
    expect(pushdown.datasetId, 'Triceps_Pushdown');
  });
}
