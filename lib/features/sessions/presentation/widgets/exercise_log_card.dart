import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/database/database.dart';
import '../../../../core/database/enums.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/units/unit_system.dart';
import '../../../../core/utils/enum_label.dart';
import '../../../../core/widgets/reason_text.dart';
import '../../../../core/widgets/undo_snackbar.dart';
import '../../../exercises/domain/library_builder.dart';
import '../../../exercises/presentation/exercise_providers.dart';
import '../../../exercises/presentation/widgets/exercise_thumb.dart';
import '../../../exercises/presentation/widgets/image_viewer.dart';
import '../../../nutrition/domain/serving.dart' show parseLocaleNumber;
import '../../../stats/domain/new_pr.dart';
import '../../../training/domain/progression.dart';
import '../../../training/presentation/training_providers.dart';
import '../../domain/session_logic.dart';
import '../../domain/superset.dart';
import '../rest_timer.dart';
import '../session_providers.dart';

String formatWeight(double w) =>
    w == w.roundToDouble() ? w.toInt().toString() : w.toStringAsFixed(1);

/// A typed weight: "102.5" or "102,5" → 102.5. Null if it isn't a number
/// between 0 and 1000 (rounded to 2 decimals).
double? parseWeightInput(String text) {
  final v = parseLocaleNumber(text);
  if (v == null || v.isNaN || v < 0 || v > 1000) return null;
  return (v * 100).roundToDouble() / 100;
}

/// Number-keypad dialog for the set editor's weight. Null = cancelled.
Future<double?> promptWeight(BuildContext context, double current, Unit unit) {
  final controller = TextEditingController(text: formatWeight(current))
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: formatWeight(current).length,
    );
  return showDialog<double>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) {
        final value = parseWeightInput(controller.text);
        void submit() {
          if (value != null) Navigator.pop(dialogContext, value);
        }

        return AlertDialog(
          title: const Text('Weight'),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              suffixText: unit.label,
              errorText: value == null ? 'Enter a weight from 0 to 1000' : null,
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: value == null ? null : submit,
              child: const Text('Set'),
            ),
          ],
        );
      },
    ),
  );
}

/// One exercise in an active workout.
///
/// Shows today's recommended target (with its reason), then one row per
/// planned set: tap ✓ to log it exactly as planned — ONE tap — or tap the
/// row to adjust it first. Extra/warm-up sets use the stepper editor.
class ExerciseLogCard extends ConsumerStatefulWidget {
  const ExerciseLogCard({
    super.key,
    required this.sessionId,
    required this.item,
    required this.exercise,
    required this.unit,
    this.superset,
    this.nextInRound,
    this.onLinkNext,
    this.onUnlink,
  });

  final int sessionId;
  final SessionItem item;
  final Exercise exercise;
  final Unit unit;

  /// Where this exercise sits in its superset; null = done on its own.
  final SupersetSlot? superset;

  /// The exercise to go to after logging a set here, when it's part of a
  /// superset (the next one, or back to the first after the last).
  final String? nextInRound;

  /// Null when there's no exercise below this one to pair with.
  final VoidCallback? onLinkNext;
  final VoidCallback? onUnlink;

  @override
  ConsumerState<ExerciseLogCard> createState() => _ExerciseLogCardState();
}

class _ExerciseLogCardState extends ConsumerState<ExerciseLogCard> {
  double? _weight;
  int? _reps;
  bool _isWarmup = false;
  bool _seeded = false;
  bool _logging = false;

  /// Null = decide from whether there's a usable target.
  bool? _editorOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sets =
        ref.watch(setsProvider(widget.item.id)).valueOrNull ?? const [];
    final target = ref.watch(
      sessionTargetProvider((
        sessionId: widget.sessionId,
        exerciseId: widget.exercise.id,
      )),
    );
    final suggestion = ref
        .watch(
          setSuggestionProvider(
            SuggestionArg(
              sessionItemId: widget.item.id,
              exerciseId: widget.exercise.id,
              sessionId: widget.sessionId,
            ),
          ),
        )
        .valueOrNull;

    // Seed the editor once: the first planned set, else the last-set prefill.
    if (!_seeded && (target != null || suggestion != null)) {
      final first = target?.sets.firstOrNull;
      _weight = first?.weight ?? suggestion?.weight;
      _reps = first?.reps ?? suggestion?.reps;
      _seeded = true;
    }
    final weight = _weight ?? (widget.unit == Unit.kg ? 20 : 45);
    final reps = _reps ?? 10;

    final workingLogged = sets.where((s) => !s.isWarmup).length;
    final pending = target == null
        ? const <SetTarget>[]
        : target.sets.skip(workingLogged).toList();
    final hasWeights = target != null && target.weight != null;
    final editorOpen = _editorOpen ?? !hasWeights;
    final rest = target?.restSec ?? defaultRestSeconds;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: Space.s - 2),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.s, Space.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Header(
              exercise: widget.exercise,
              superset: widget.superset,
              canLinkNext: widget.onLinkNext != null,
              images:
                  linkedDataset(
                    widget.exercise,
                    ref.watch(datasetByIdProvider),
                  )?.imageAssets ??
                  const [],
              onMenu: (v) => _onMenu(context, v, sets.isEmpty),
            ),
            if (target != null) ...[
              const SizedBox(height: Space.s),
              _TargetStrip(
                target: target,
                onSwap: target.kind == TargetKind.deload && sets.isEmpty
                    ? () => _swap(context)
                    : null,
              ),
            ],
            const SizedBox(height: Space.s),
            for (final s in sets) _LoggedRow(set: s, unit: widget.unit),
            for (var i = 0; i < pending.length; i++)
              _PlannedRow(
                number: workingLogged + i + 1,
                target: pending[i],
                fallbackWeight: weight,
                unit: widget.unit,
                // Only the next set is one-tap; later ones wait their turn.
                onLog: i == 0
                    ? () => _log(
                        pending[i].weight ?? weight,
                        pending[i].reps,
                        warmup: false,
                        rest: rest,
                      )
                    : null,
                onAdjust: () => setState(() {
                  _weight = pending[i].weight ?? weight;
                  _reps = pending[i].reps;
                  _isWarmup = false;
                  _editorOpen = true;
                }),
              ),
            if (sets.isEmpty && pending.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.xs),
                child: Text(
                  'No sets yet — log your first below.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            if (editorOpen) ...[
              const Divider(height: Space.l),
              _Editor(
                unit: widget.unit,
                weight: weight,
                reps: reps,
                isWarmup: _isWarmup,
                onWeight: (w) => setState(() => _weight = w),
                onReps: (r) => setState(() => _reps = r),
                onWarmup: (v) => setState(() => _isWarmup = v),
                onLog: () => _log(weight, reps, warmup: _isWarmup, rest: rest),
              ),
            ] else
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _editorOpen = true),
                  icon: const Icon(Icons.tune, size: 18),
                  label: const Text('Custom / warm-up set'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _log(
    double weight,
    int reps, {
    required bool warmup,
    required int rest,
  }) async {
    // A quick double-tap must not log the same set twice.
    if (_logging) return;
    _logging = true;
    final int setId;
    try {
      setId = await ref
          .read(sessionRepositoryProvider)
          .addSet(
            widget.item.id,
            weight: weight,
            reps: reps,
            isWarmup: warmup,
            restSec: warmup ? null : rest,
          );
    } finally {
      _logging = false;
    }
    if (!mounted) return;
    setState(() {
      _weight = weight;
      _reps = reps;
      _isWarmup = false;
      // Back to one-tap mode once a planned set has been adjusted + logged.
      if (_editorOpen == true && !warmup) _editorOpen = null;
    });
    ref.invalidate(setsProvider(widget.item.id));
    if (!warmup) {
      final superset = widget.superset;
      if (superset != null && !superset.isLast) {
        // Mid-superset: no rest — go straight to the next exercise.
        ref.read(restTimerProvider.notifier).skip();
        _nudgeNext(superset);
      } else {
        ref.read(restTimerProvider.notifier).start(rest);
        if (superset != null) _nudgeNext(superset);
      }
      await _celebrateIfPr(setId, weight, reps);
    }
  }

  /// "Superset A: now Bench Press — no rest" after a superset set.
  void _nudgeNext(SupersetSlot superset) {
    final next = widget.nextInRound;
    if (next == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text(
            superset.isLast
                ? 'Superset ${superset.letter} round done — rest, then '
                      'back to $next'
                : 'Superset ${superset.letter}: now $next — no rest',
          ),
        ),
      );
  }

  /// A small celebration (haptic + snackbar) when [setId] is a new PR.
  Future<void> _celebrateIfPr(int setId, double weight, int reps) async {
    // Cosmetic: a failed PR check must never disturb logging.
    final List<({double weight, int reps})> previous;
    try {
      previous = await ref
          .read(sessionRepositoryProvider)
          .previousWorkingSets(widget.exercise.id, excludeSetId: setId);
    } catch (_) {
      return;
    }
    final pr = newPrFor(
      weight: weight,
      reps: reps,
      isWarmup: false,
      previous: previous,
    );
    if (pr == null || !mounted) return;
    HapticFeedback.mediumImpact();
    final theme = Theme.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: theme.colorScheme.tertiaryContainer,
          content: Row(
            children: [
              Icon(
                Icons.emoji_events,
                color: theme.colorScheme.onTertiaryContainer,
              ),
              const SizedBox(width: Space.s),
              Expanded(
                child: Text(
                  'New PR! ${widget.exercise.name} '
                  '${formatWeight(weight)} ${widget.unit.label} × $reps — '
                  '${pr.kind == PrKind.heaviest ? 'heaviest ever' : 'best estimated 1RM'}',
                  style: TextStyle(
                    color: theme.colorScheme.onTertiaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }

  Future<void> _onMenu(BuildContext context, String v, bool noSets) async {
    switch (v) {
      case 'info':
        context.push('/exercises/${widget.exercise.id}');
      case 'swap':
        await _swap(context);
      case 'remove':
        await _removeExercise(context);
      case 'link':
        widget.onLinkNext?.call();
      case 'unlink':
        widget.onUnlink?.call();
    }
  }

  Future<void> _swap(BuildContext context) async {
    final routineAlts = ref.read(
      slotAlternativesProvider((
        sessionId: widget.sessionId,
        exerciseId: widget.exercise.id,
      )),
    );
    final options = [
      ...routineAlts,
      for (final e in ref.read(swapOptionsProvider(widget.exercise.id)))
        if (!routineAlts.any((a) => a.id == e.id)) e,
    ];
    final chosen = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.page,
                0,
                Space.page,
                Space.s,
              ),
              child: Text(
                'Swap ${widget.exercise.name} for today',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.page,
                0,
                Space.page,
                Space.s,
              ),
              child: const ReasonText(
                'Same main muscle. A fresh movement often breaks a plateau; '
                'your routine stays as it is.',
              ),
            ),
            if (options.isEmpty)
              const ListTile(title: Text('No similar exercises found.')),
            for (final e in options)
              ListTile(
                minTileHeight: Tap.min,
                leading: const Icon(Icons.swap_horiz),
                title: Text(e.name),
                subtitle: Text(e.primaryMuscles.map((m) => m.label).join(', ')),
                onTap: () => Navigator.pop(context, e.id),
              ),
            const SizedBox(height: Space.s),
          ],
        ),
      ),
    );
    if (chosen == null) return;
    final ok = await ref
        .read(sessionRepositoryProvider)
        .swapExercise(widget.item.id, chosen);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sets are already logged — add the other exercise '
            'separately instead.',
          ),
        ),
      );
    }
  }

  Future<void> _removeExercise(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remove exercise?'),
        content: Text(
          'Remove ${widget.exercise.name} and its sets from this '
          'workout?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(sessionRepositoryProvider).removeItem(widget.item.id);
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.exercise,
    required this.images,
    required this.onMenu,
    this.superset,
    this.canLinkNext = false,
  });
  final Exercise exercise;
  final SupersetSlot? superset;
  final bool canLinkNext;

  /// Picture-library frames (empty if not linked).
  final List<String> images;
  final ValueChanged<String> onMenu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        if (images.isNotEmpty) ...[
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => showExerciseImages(
              context,
              assets: images,
              title: exercise.name,
            ),
            child: ExerciseThumb(asset: images.first, size: 64),
          ),
          const SizedBox(width: Space.m),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (superset != null) ...[
                    SupersetBadge(label: superset!.label),
                    const SizedBox(width: Space.s),
                  ],
                  Expanded(
                    child: Text(
                      exercise.name,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
              Text(
                exercise.primaryMuscles.map((m) => m.label).join(', '),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        PopupMenuButton<String>(
          tooltip: 'Exercise options',
          onSelected: onMenu,
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'info', child: Text('How to & history')),
            const PopupMenuItem(
              value: 'swap',
              child: Text('Swap for a similar one'),
            ),
            if (canLinkNext && !(superset != null && !superset!.isLast))
              const PopupMenuItem(
                value: 'link',
                child: Text('Superset with next exercise'),
              ),
            if (superset != null)
              const PopupMenuItem(
                value: 'unlink',
                child: Text('Remove from superset'),
              ),
            const PopupMenuItem(
              value: 'remove',
              child: Text('Remove from workout'),
            ),
          ],
        ),
      ],
    );
  }
}

class _TargetStrip extends StatelessWidget {
  const _TargetStrip({required this.target, this.onSwap});
  final ExerciseTarget target;
  final VoidCallback? onSwap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = StatusColors.of(context);
    final (icon, label) = switch (target.kind) {
      TargetKind.increase => (Icons.trending_up, 'Add weight'),
      TargetKind.addRep => (Icons.add_circle_outline, 'Beat last time'),
      TargetKind.deload => (Icons.south, 'Deload'),
      TargetKind.firstTime => (Icons.flag_outlined, 'First time'),
    };
    final noteColor = switch (target.trend) {
      LiftTrend.maintained || LiftTrend.progressing => status.good,
      LiftTrend.stalled || LiftTrend.rebuilding => status.warn,
      LiftTrend.tooEarly => theme.colorScheme.onSurfaceVariant,
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(Space.m),
      margin: const EdgeInsets.only(right: Space.s),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(Radii.m),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: Space.s),
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
              const Spacer(),
              Icon(
                Icons.timer_outlined,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: Space.xs),
              Text(
                '${target.restSec ~/ 60}:${(target.restSec % 60).toString().padLeft(2, '0')} rest',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.xs),
          ReasonText(target.reason, maxLines: 4),
          if (target.trendNote != null &&
              !target.reason.contains(target.trendNote!)) ...[
            const SizedBox(height: Space.xs),
            ReasonText(target.trendNote!, color: noteColor),
          ],
          if (onSwap != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: onSwap,
                icon: const Icon(Icons.swap_horiz, size: 18),
                label: const Text('Swap instead'),
              ),
            ),
        ],
      ),
    );
  }
}

class _SetNumber extends StatelessWidget {
  const _SetNumber(this.label, {this.done = false, this.warmup = false});
  final String label;
  final bool done;
  final bool warmup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done
            ? (warmup ? scheme.surfaceContainerHighest : scheme.primary)
            : Colors.transparent,
        border: done ? null : Border.all(color: scheme.outlineVariant),
      ),
      child: Text(
        warmup ? 'W' : label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: done && !warmup ? scheme.onPrimary : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// A set not logged yet: the plan, with a one-tap ✓.
class _PlannedRow extends StatelessWidget {
  const _PlannedRow({
    required this.number,
    required this.target,
    required this.fallbackWeight,
    required this.unit,
    required this.onLog,
    required this.onAdjust,
  });

  final int number;
  final SetTarget target;
  final double fallbackWeight;
  final Unit unit;
  final VoidCallback? onLog;
  final VoidCallback onAdjust;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final w = target.weight;
    return InkWell(
      onTap: onAdjust,
      borderRadius: BorderRadius.circular(Radii.s),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xxs),
        child: Row(
          children: [
            _SetNumber('$number'),
            const SizedBox(width: Space.m),
            Expanded(
              child: Text(
                w == null
                    ? 'pick weight × ${target.reps}'
                    : '${formatWeight(w)} ${unit.label} × ${target.reps}',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: onLog == null
                      ? theme.colorScheme.onSurfaceVariant
                      : theme.colorScheme.onSurface,
                ),
              ),
            ),
            SizedBox(
              width: Tap.workout,
              height: Tap.min,
              child: onLog == null
                  ? Icon(Icons.check, color: theme.colorScheme.outlineVariant)
                  : FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(Tap.workout, Tap.min),
                      ),
                      onPressed: w == null && fallbackWeight <= 0
                          ? null
                          : onLog,
                      child: const Icon(Icons.check),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoggedRow extends ConsumerWidget {
  const _LoggedRow({required this.set, required this.unit});

  final WorkoutSet set;
  final Unit unit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => _editSet(context, ref),
      borderRadius: BorderRadius.circular(Radii.s),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xxs),
        child: Row(
          children: [
            _SetNumber('${set.setNumber}', done: true, warmup: set.isWarmup),
            const SizedBox(width: Space.m),
            Expanded(
              child: Text(
                '${formatWeight(set.weight)} ${unit.label} × ${set.reps}'
                '${set.isWarmup ? '  warm-up' : ''}',
                style: theme.textTheme.bodyLarge,
              ),
            ),
            IconButton(
              tooltip: 'Delete set',
              icon: Icon(
                Icons.delete_outline,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                final repo = ref.read(sessionRepositoryProvider);
                await repo.deleteSet(set.id);
                showUndoSnackBar(
                  messenger,
                  'Set deleted',
                  () => repo.restoreSet(set),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editSet(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<({double weight, int reps})>(
      context: context,
      builder: (_) =>
          _EditSetDialog(weight: set.weight, reps: set.reps, unit: unit),
    );
    if (result == null) return;
    await ref
        .read(sessionRepositoryProvider)
        .updateSet(set.id, weight: result.weight, reps: result.reps);
  }
}

/// Weight/reps steppers + warm-up toggle + Log button.
class _Editor extends StatelessWidget {
  const _Editor({
    required this.unit,
    required this.weight,
    required this.reps,
    required this.isWarmup,
    required this.onWeight,
    required this.onReps,
    required this.onWarmup,
    required this.onLog,
  });

  final Unit unit;
  final double weight;
  final int reps;
  final bool isWarmup;
  final ValueChanged<double> onWeight;
  final ValueChanged<int> onReps;
  final ValueChanged<bool> onWarmup;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    final step = unit.defaultStep;
    return Padding(
      padding: const EdgeInsets.only(right: Space.s),
      child: Column(
        children: [
          Row(
            children: [
              _BigStepper(
                label: 'Weight (${unit.label})',
                valueLabel: formatWeight(weight),
                onDec: weight - step >= 0
                    ? () => onWeight(weight - step)
                    : null,
                onInc: () => onWeight(weight + step),
                onTapValue: () async {
                  final typed = await promptWeight(context, weight, unit);
                  if (typed != null) onWeight(typed);
                },
              ),
              const SizedBox(width: Space.s),
              _BigStepper(
                label: 'Reps',
                valueLabel: '$reps',
                onDec: reps > 1 ? () => onReps(reps - 1) : null,
                onInc: () => onReps(reps + 1),
              ),
            ],
          ),
          const SizedBox(height: Space.s),
          Row(
            children: [
              FilterChip(
                label: const Text('Warm-up'),
                selected: isWarmup,
                onSelected: onWarmup,
              ),
              const Spacer(),
              FilledButton.icon(
                // Lives in a Row, so size to content (theme default is full
                // width).
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, Tap.min),
                ),
                onPressed: onLog,
                icon: const Icon(Icons.add),
                label: const Text('Add set'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Compact stepper dialog to edit an already-logged set's weight/reps.
class _EditSetDialog extends StatefulWidget {
  const _EditSetDialog({
    required this.weight,
    required this.reps,
    required this.unit,
  });

  final double weight;
  final int reps;
  final Unit unit;

  @override
  State<_EditSetDialog> createState() => _EditSetDialogState();
}

class _EditSetDialogState extends State<_EditSetDialog> {
  late double _weight = widget.weight;
  late int _reps = widget.reps;

  @override
  Widget build(BuildContext context) {
    final step = widget.unit.defaultStep;
    return AlertDialog(
      title: const Text('Edit set'),
      content: SizedBox(
        width: 280,
        child: Row(
          children: [
            _BigStepper(
              label: 'Weight (${widget.unit.label})',
              valueLabel: formatWeight(_weight),
              onDec: _weight - step >= 0
                  ? () => setState(() => _weight -= step)
                  : null,
              onInc: () => setState(() => _weight += step),
            ),
            const SizedBox(width: Space.s),
            _BigStepper(
              label: 'Reps',
              valueLabel: '$_reps',
              onDec: _reps > 1 ? () => setState(() => _reps -= 1) : null,
              onInc: () => setState(() => _reps += 1),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () =>
              Navigator.pop(context, (weight: _weight, reps: _reps)),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _BigStepper extends StatelessWidget {
  const _BigStepper({
    required this.label,
    required this.valueLabel,
    required this.onDec,
    required this.onInc,
    this.onTapValue,
  });

  final String label;
  final String valueLabel;
  final VoidCallback? onDec;
  final VoidCallback? onInc;

  /// Tap the number to type it (number keypad); null = not typeable.
  final VoidCallback? onTapValue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const size = Size.square(Tap.min);
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: Space.xs),
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: 'Decrease $label',
                style: IconButton.styleFrom(minimumSize: size),
                onPressed: onDec,
                icon: const Icon(Icons.remove),
              ),
              Expanded(
                child: onTapValue == null
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          valueLabel,
                          style: theme.textTheme.headlineSmall,
                        ),
                      )
                    : Semantics(
                        button: true,
                        label: 'Type $label',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(Radii.s),
                          onTap: onTapValue,
                          child: SizedBox(
                            height: Tap.min,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                valueLabel,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  decoration: TextDecoration.underline,
                                  decorationStyle: TextDecorationStyle.dotted,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
              IconButton.filledTonal(
                tooltip: 'Increase $label',
                style: IconButton.styleFrom(minimumSize: size),
                onPressed: onInc,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Small "A1"-style tag marking an exercise's place in a superset.
class SupersetBadge extends StatelessWidget {
  const SupersetBadge({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: scheme.onTertiaryContainer,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Frames the exercises of one superset together, with how to do it.
class SupersetFrame extends StatelessWidget {
  const SupersetFrame({
    super.key,
    required this.letter,
    required this.lastLabel,
    required this.children,
  });
  final String letter;

  /// e.g. "A2" — the exercise after which you rest.
  final String lastLabel;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: Space.s),
      padding: const EdgeInsets.only(left: Space.s),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: scheme.tertiary, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: Space.xs, left: Space.xs),
            child: Row(
              children: [
                Icon(Icons.link, size: 18, color: scheme.tertiary),
                const SizedBox(width: Space.xs),
                Text(
                  'Superset $letter',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: scheme.tertiary,
                  ),
                ),
                const SizedBox(width: Space.s),
                Expanded(
                  child: Text(
                    'One set of each back-to-back, rest after $lastLabel',
                    maxLines: 2,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}
