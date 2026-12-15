import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/reason_text.dart';
import '../domain/models.dart';
import '../domain/plan_volume.dart';
import '../domain/program_library.dart';
import '../domain/program_templates.dart';
import 'library_providers.dart';
import 'training_providers.dart';
import 'widgets/volume_compare.dart';

/// "Use this program": makes [program] your rotation (one routine per
/// distinct day). Existing routines leave the rotation but are kept;
/// logged workouts are untouched. Returns true if it was applied.
Future<bool> useLibraryProgram(
  BuildContext context,
  WidgetRef ref,
  LibraryProgram program,
) async {
  final plan = libraryAsTemplate(program);
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('Use ${program.name}?'),
      content: Text(
        'Creates ${plan.days.length} routines in this order: '
        '${plan.days.map((d) => d.name).join(' → ')}. Your current '
        'routines leave the rotation but are kept, and your logged '
        'workouts don\'t change.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Use program'),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  await ref
      .read(trainingRepositoryProvider)
      .applyProgram(plan, resolve: ref.read(exerciseResolverProvider));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${program.name} is your plan — Today shows the next day',
        ),
      ),
    );
  }
  return true;
}

/// What you can do with an exercise from a library program.
Future<void> libraryExerciseActions(
  BuildContext context,
  WidgetRef ref,
  ProgramSlot slot,
) async {
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(
              slot.exercise,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            subtitle: Text(
              '${slot.sets} × ${slot.repMin}–${slot.repMax} in '
              'this program',
            ),
          ),
          ListTile(
            minTileHeight: Tap.min,
            leading: const Icon(Icons.shuffle),
            title: const Text('Add as an alternative in one of my routines'),
            subtitle: const Text('Joins that slot\'s variety cycle'),
            onTap: () => Navigator.pop(context, 'alt'),
          ),
          ListTile(
            minTileHeight: Tap.min,
            leading: const Icon(Icons.swap_horiz),
            title: const Text('Replace an exercise in one of my routines'),
            onTap: () => Navigator.pop(context, 'replace'),
          ),
          ListTile(
            minTileHeight: Tap.min,
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('How to & my history'),
            onTap: () => Navigator.pop(context, 'info'),
          ),
          const SizedBox(height: Space.s),
        ],
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  final exerciseId = await ref.read(exerciseResolverProvider)(slot.exercise);
  if (exerciseId == null || !context.mounted) return;
  if (action == 'info') {
    context.push('/exercises/$exerciseId');
    return;
  }
  final target = await _chooseSlot(
    context,
    ref,
    title: action == 'alt'
        ? 'Add ${slot.exercise} as an alternative to…'
        : 'Replace which exercise with ${slot.exercise}?',
  );
  if (target == null || !context.mounted) return;
  final change = action == 'alt'
      ? AddAlternative(target.routineId, target.index, exerciseId)
      : ReplaceExercise(target.routineId, target.index, exerciseId);
  final description = action == 'alt'
      ? '${slot.exercise} added as an alternative to ${target.itemName} '
            '(${target.routineName})'
      : '${target.itemName} replaced by ${slot.exercise} '
            '(${target.routineName})';
  await previewAndApply(
    context,
    ref,
    change,
    description,
    mainLiftName: touchesMainLift(change) ? target.itemName : null,
  );
}

/// Copy a library day into a new routine of your own.
Future<void> copyLibraryDay(
  BuildContext context,
  WidgetRef ref,
  String programName,
  ProgramDay day,
) async {
  final nameCtrl = TextEditingController(text: '${day.name} ($programName)');
  var addToRotation = false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Copy day as a routine'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Routine name'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: addToRotation,
              onChanged: (v) => setState(() => addToRotation = v),
              title: const Text('Add to my rotation'),
              subtitle: const Text('Off = saved for later, Today ignores it'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Preview'),
          ),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  final resolve = ref.read(exerciseResolverProvider);
  final items = <RoutineItemPlan>[];
  for (final s in day.slots) {
    final id = await resolve(s.exercise);
    if (id == null) continue;
    items.add(
      RoutineItemPlan(
        exerciseId: id,
        targetSets: s.sets,
        repMin: s.repMin,
        repMax: s.repMax,
        restSec: s.restSec,
      ),
    );
  }
  if (!context.mounted) return;
  final name = nameCtrl.text.trim().isEmpty ? day.name : nameCtrl.text.trim();
  await previewAndApply(
    context,
    ref,
    CopyDay(name, items, addToRotation: addToRotation),
    'Copied "$name" as a routine${addToRotation ? ' (in rotation)' : ''}',
  );
}

typedef _Target = ({
  int routineId,
  int index,
  String routineName,
  String itemName,
});

Future<_Target?> _chooseSlot(
  BuildContext context,
  WidgetRef ref, {
  required String title,
}) {
  final routines = [
    ...?ref.read(routinePlansProvider).valueOrNull,
  ]..sort((a, b) => (a.rotationIndex ?? 999).compareTo(b.rotationIndex ?? 999));
  final infos = ref.read(exerciseInfoProvider);
  return showModalBottomSheet<_Target>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      builder: (context, scroll) => ListView(
        controller: scroll,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Space.page,
              0,
              Space.page,
              Space.s,
            ),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          if (routines.isEmpty)
            const ListTile(
              title: Text(
                'You have no routines yet — copy a whole day '
                'instead, or pick a program first.',
              ),
            ),
          for (final r in routines)
            ExpansionTile(
              initiallyExpanded: r.rotationIndex != null,
              title: Text(r.name),
              subtitle: Text(
                r.rotationIndex == null
                    ? 'Not in rotation'
                    : '#${r.rotationIndex! + 1} in rotation',
              ),
              children: [
                for (var i = 0; i < r.items.length; i++)
                  ListTile(
                    minTileHeight: Tap.min,
                    title: Text(infos[r.items[i].exerciseId]?.name ?? '?'),
                    subtitle: i == 0
                        ? const Text(
                            'Main lift — changing it resets progress '
                            'tracking',
                          )
                        : Text(
                            '${r.items[i].targetSets} × '
                            '${r.items[i].repMin}–${r.items[i].repMax}'
                            '${r.items[i].alternatives.isEmpty ? '' : ' · '
                                      '${r.items[i].alternatives.length} alternative(s)'}',
                          ),
                    trailing: i == 0
                        ? Icon(
                            Icons.lock_outline,
                            color: StatusColors.of(context).warn,
                          )
                        : null,
                    onTap: () => Navigator.pop(context, (
                      routineId: r.id,
                      index: i,
                      routineName: r.name,
                      itemName: infos[r.items[i].exerciseId]?.name ?? '?',
                    )),
                  ),
              ],
            ),
        ],
      ),
    ),
  );
}

/// Shows what [change] does to your weekly hard sets per muscle (before →
/// after vs the 10–20 band), warns if it pushes a muscle further outside it,
/// and applies it on confirm (with Undo).
Future<void> previewAndApply(
  BuildContext context,
  WidgetRef ref,
  LibraryChange change,
  String description, {
  String? mainLiftName,
}) async {
  final preview = previewChange(
    routines: ref.read(routinePlansProvider).valueOrNull ?? const [],
    change: change,
    byId: ref.read(exerciseInfoProvider),
    sessionsPerWeek: ref.read(usualSessionsPerWeekProvider),
  );
  final changed = preview.changed;
  final ok = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) {
      final theme = Theme.of(context);
      final status = StatusColors.of(context);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          Space.page,
          0,
          Space.page,
          Space.page,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Preview', style: theme.textTheme.titleLarge),
            const SizedBox(height: Space.xs),
            Text(description, style: theme.textTheme.bodyLarge),
            if (change is AddAlternative)
              const ReasonText(
                'Volume below is for the sessions when this '
                'alternative comes round in the variety cycle.',
              ),
            if (change is CopyDay && !change.addToRotation)
              const ReasonText(
                'Not added to your rotation, so your weekly '
                'volume doesn\'t change until you add it.',
              ),
            if (mainLiftName != null) ...[
              const SizedBox(height: Space.m),
              Container(
                padding: const EdgeInsets.all(Space.m),
                decoration: BoxDecoration(
                  color: status.warn.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(Radii.m),
                ),
                child: Text(
                  '$mainLiftName is a main lift. Changing it resets progress '
                  'tracking for this slot — your history stays, but targets '
                  'start again for the new exercise.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
            const SizedBox(height: Space.l),
            Text(
              'Weekly hard sets (bar = after, line = now)',
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: Space.s),
            if (changed.isEmpty)
              const ReasonText('No change to weekly sets per muscle.')
            else
              VolumeCompare(
                primary: preview.after,
                compare: preview.before,
                compareLabel: 'now',
                only: changed,
              ),
            for (final w in preview.warnings)
              Padding(
                padding: const EdgeInsets.only(top: Space.s),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: status.warn,
                    ),
                    const SizedBox(width: Space.xs),
                    Expanded(child: ReasonText(w, color: status.warn)),
                  ],
                ),
              ),
            const SizedBox(height: Space.l),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(Tap.button),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                mainLiftName != null ? 'Change main lift anyway' : 'Apply',
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
    },
  );
  if (ok != true || !context.mounted) return;
  await ref.read(libraryChangeServiceProvider).apply(change, description);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(description),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => ref.read(libraryChangeServiceProvider).undoLast(),
      ),
    ),
  );
}
