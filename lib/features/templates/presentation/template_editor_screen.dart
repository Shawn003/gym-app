import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/enum_label.dart';
import '../../sessions/domain/superset.dart';
import '../../sessions/presentation/widgets/exercise_log_card.dart'
    show SupersetBadge;
import '../data/template_repository.dart';
import '../domain/template_view.dart';
import 'template_providers.dart';
import '../../../core/theme/tokens.dart';

const _minSets = 1, _maxSets = 12;
const _minReps = 1, _maxReps = 50;

class TemplateEditorScreen extends ConsumerStatefulWidget {
  const TemplateEditorScreen({super.key, required this.templateId});

  final int templateId;

  @override
  ConsumerState<TemplateEditorScreen> createState() =>
      _TemplateEditorScreenState();
}

class _TemplateEditorScreenState extends ConsumerState<TemplateEditorScreen> {
  final _nameController = TextEditingController();
  bool _hydrated = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  int get _id => widget.templateId;
  TemplateRepository get _repo => ref.read(templateRepositoryProvider);

  @override
  Widget build(BuildContext context) {
    final asyncTemplate = ref.watch(templateProvider(_id));
    final template = asyncTemplate.valueOrNull;

    // Hydrate local editors once from the first snapshot.
    if (template != null && !_hydrated) {
      _hydrated = true;
      _nameController.text = template.name;
    }

    final asyncItems = ref.watch(templateItemsProvider(_id));

    return Scaffold(
      appBar: AppBar(title: const Text('Edit routine')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/templates/$_id/add'),
        icon: const Icon(Icons.add),
        label: const Text('Add exercise'),
      ),
      body: template == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.l,
                    Space.m,
                    Space.l,
                    0,
                  ),
                  child: TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) => _repo.updateMeta(_id, name: v),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                    Space.l,
                    Space.m,
                    Space.l,
                    Space.xs,
                  ),
                  child: Text.rich(
                    TextSpan(
                      text:
                          'Exercises — targets drive your daily recommendations',
                      style: TextStyle(fontWeight: FontWeight.w600),
                      children: [
                        TextSpan(
                          text:
                              '\nTap the link icon to superset an exercise '
                              'with the one below it.',
                          style: TextStyle(fontWeight: FontWeight.normal),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: asyncItems.when(
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (e, _) => Center(child: Text('Error: $e')),
                    data: (items) => _ItemsList(items: items, repo: _repo),
                  ),
                ),
              ],
            ),
    );
  }
}

class _ItemsList extends StatelessWidget {
  const _ItemsList({required this.items, required this.repo});

  final List<TemplateItemView> items;
  final TemplateRepository repo;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Space.xl),
          child: Text(
            'No exercises yet.\nTap “Add exercise” to build this routine.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.outline),
          ),
        ),
      );
    }
    final groups = [for (final v in items) v.item.supersetGroup];
    final slots = supersetSlots(groups);
    Future<void> save(List<int?> updated) => repo.setSupersetGroups({
      for (var i = 0; i < items.length; i++)
        if (updated[i] != groups[i]) items[i].item.id: updated[i],
    });

    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(Space.m, 0, Space.m, Space.xxl * 3),
      itemCount: items.length,
      onReorderItem: (oldIndex, newIndex) {
        // newIndex is already adjusted for the removed item.
        final ids = items.map((e) => e.item.id).toList();
        final moved = ids.removeAt(oldIndex);
        ids.insert(newIndex, moved);
        repo.reorderItems(ids);
      },
      itemBuilder: (context, i) {
        final view = items[i];
        final slot = slots[i];
        return _ItemCard(
          key: ValueKey(view.item.id),
          index: i,
          view: view,
          repo: repo,
          superset: slot,
          // The next exercise is already linked unless this is the last of
          // its superset.
          onLinkNext: i + 1 < items.length && (slot == null || slot.isLast)
              ? () => save(linkWithNext(groups, i))
              : null,
          onUnlink: slot == null ? null : () => save(unlink(groups, i)),
        );
      },
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    super.key,
    required this.index,
    required this.view,
    required this.repo,
    this.superset,
    this.onLinkNext,
    this.onUnlink,
  });

  final int index;
  final TemplateItemView view;
  final TemplateRepository repo;
  final SupersetSlot? superset;
  final VoidCallback? onLinkNext;
  final VoidCallback? onUnlink;

  @override
  Widget build(BuildContext context) {
    final item = view.item;
    final muscles = view.exercise.primaryMuscles.map((m) => m.label).join(', ');

    final scheme = Theme.of(context).colorScheme;
    final slot = superset;
    return Card(
      // Superset partners sit close together with a coloured edge.
      margin: EdgeInsets.only(
        top: slot != null && !slot.isFirst ? Space.xs / 2 : Space.s,
        bottom: slot != null && !slot.isLast ? Space.xs / 2 : Space.s,
      ),
      shape: slot == null
          ? null
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Radii.m),
              side: BorderSide(color: scheme.tertiary, width: 1.5),
            ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Space.xs, Space.s, Space.s, Space.s),
        child: Column(
          children: [
            Row(
              children: [
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: Space.s),
                    child: Icon(Icons.drag_handle),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (slot != null) ...[
                            SupersetBadge(label: slot.label),
                            const SizedBox(width: Space.s),
                          ],
                          Expanded(
                            child: Text(
                              view.exercise.name,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        muscles,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onUnlink != null)
                  IconButton(
                    tooltip: 'Remove from superset',
                    icon: Icon(Icons.link_off, color: scheme.tertiary),
                    onPressed: onUnlink,
                  ),
                if (onLinkNext != null)
                  IconButton(
                    tooltip: 'Superset with next exercise',
                    icon: const Icon(Icons.add_link),
                    onPressed: onLinkNext,
                  ),
                IconButton(
                  tooltip: 'Remove',
                  icon: const Icon(Icons.close),
                  onPressed: () => repo.removeItem(item.id),
                ),
              ],
            ),
            const SizedBox(height: Space.xs),
            Wrap(
              alignment: WrapAlignment.spaceEvenly,
              spacing: 8,
              runSpacing: 4,
              children: [
                _Stepper(
                  label: 'Sets',
                  value: item.targetSets,
                  onChanged: (v) => repo.updateTargets(item.id, targetSets: v),
                  min: _minSets,
                  max: _maxSets,
                ),
                _Stepper(
                  label: 'Min reps',
                  value: item.repMin,
                  onChanged: (v) => repo.updateTargets(item.id, repMin: v),
                  min: _minReps,
                  max: item.repMax,
                ),
                _Stepper(
                  label: 'Max reps',
                  value: item.repMax,
                  onChanged: (v) => repo.updateTargets(item.id, repMax: v),
                  min: item.repMin,
                  max: _maxReps,
                ),
              ],
            ),
            const SizedBox(height: Space.s),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.s),
              child: Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _restOptions.contains(item.restSec)
                          ? item.restSec
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Rest',
                        isDense: true,
                      ),
                      items: [
                        for (final r in _restOptions)
                          DropdownMenuItem(value: r, child: Text(_fmtRest(r))),
                      ],
                      onChanged: (v) {
                        if (v != null) repo.updateTargets(item.id, restSec: v);
                      },
                    ),
                  ),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: DropdownButtonFormField<double?>(
                      initialValue: _stepOptions.contains(item.incrementKg)
                          ? item.incrementKg
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Weight step',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<double?>(
                          value: null,
                          child: Text('Default'),
                        ),
                        for (final s in _stepOptions.whereType<double>())
                          DropdownMenuItem<double?>(
                            value: s,
                            child: Text('+$s kg'),
                          ),
                      ],
                      onChanged: (v) =>
                          repo.updateTargets(item.id, incrementKg: Value(v)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _restOptions = [45, 60, 90, 120, 150, 180, 240];
const _stepOptions = <double?>[null, 1, 1.25, 2, 2.5, 5];

String _fmtRest(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onChanged,
    required this.min,
    required this.max,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(label, style: theme.textTheme.labelSmall),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.filledTonal(
              tooltip: 'Fewer: $label',
              visualDensity: VisualDensity.compact,
              onPressed: value > min ? () => onChanged(value - 1) : null,
              icon: const Icon(Icons.remove),
            ),
            SizedBox(
              width: 40,
              child: Text(
                '$value',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'More: $label',
              visualDensity: VisualDensity.compact,
              onPressed: value < max ? () => onChanged(value + 1) : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
      ],
    );
  }
}
