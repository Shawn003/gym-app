import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/enums.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/reason_text.dart';
import '../../training/domain/models.dart';
import '../../training/presentation/training_providers.dart';
import 'template_providers.dart';

/// Your routines and the order you rotate through them
/// (e.g. Push → Pull → Legs → repeat). Drag to reorder the rotation.
class TemplatesListScreen extends ConsumerWidget {
  const TemplatesListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final asyncPlans = ref.watch(routinePlansProvider);
    final hasHistory =
        (ref.watch(sessionRecordsProvider).valueOrNull ?? const []).isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Routines')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createTemplate(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('New routine'),
      ),
      body: asyncPlans.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (plans) {
          if (plans.isEmpty) {
            return EmptyState(
              icon: Icons.list_alt,
              title: 'No routines yet',
              message:
                  'Start from a ready-made fat-loss program, '
                  '${hasHistory ? 'draft one from your logged workouts, ' : ''}'
                  'or tap “New routine” to build your own.',
              actionLabel: 'See ready-made programs',
              onAction: () => context.push('/templates/programs'),
            );
          }
          final rotation = [
            for (final p in plans)
              if (p.rotationIndex != null) p,
          ];
          final others = [
            for (final p in plans)
              if (p.rotationIndex == null) p,
          ];
          final repo = ref.read(trainingRepositoryProvider);

          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.page,
                  Space.s,
                  Space.page,
                  Space.xs,
                ),
                child: Text('Rotation', style: theme.textTheme.titleMedium),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.page,
                  0,
                  Space.page,
                  Space.s,
                ),
                child: ReasonText(
                  rotation.isEmpty
                      ? 'Nothing in your rotation yet — add routines below so '
                            'Today can tell you what\'s next.'
                      : '${rotation.map((r) => r.name).join(' → ')} → repeat. '
                            'The next workout is always the one after your last, '
                            'however long ago. Drag to reorder.',
                ),
              ),
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                onReorderItem: (oldIndex, newIndex) {
                  final ids = rotation.map((r) => r.id).toList();
                  final moved = ids.removeAt(oldIndex);
                  ids.insert(newIndex, moved);
                  repo.setRotation(ids);
                },
                children: [
                  for (var i = 0; i < rotation.length; i++)
                    _RoutineTile(
                      key: ValueKey(rotation[i].id),
                      plan: rotation[i],
                      leading: ReorderableDragStartListener(
                        index: i,
                        child: const Padding(
                          padding: EdgeInsets.all(Space.s),
                          child: Icon(Icons.drag_handle),
                        ),
                      ),
                      menu: {'out': 'Take out of rotation'},
                      onMenu: (v) => repo.setRotation([
                        for (final r in rotation)
                          if (r.id != rotation[i].id) r.id,
                      ]),
                    ),
                ],
              ),
              if (others.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.page,
                    Space.xl,
                    Space.page,
                    Space.s,
                  ),
                  child: Text(
                    'Not in rotation',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                for (final p in others)
                  _RoutineTile(
                    key: ValueKey(p.id),
                    plan: p,
                    leading: const Padding(
                      padding: EdgeInsets.all(Space.s),
                      child: Icon(Icons.list_alt),
                    ),
                    menu: {'in': 'Add to rotation'},
                    onMenu: (_) =>
                        repo.setRotation([...rotation.map((r) => r.id), p.id]),
                  ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.page,
                  Space.xl,
                  Space.page,
                  0,
                ),
                child: FilledButton.tonalIcon(
                  onPressed: () => context.push('/templates/programs'),
                  icon: const Icon(Icons.library_books_outlined),
                  label: const Text('Ready-made fat-loss programs'),
                ),
              ),
              if (hasHistory)
                Padding(
                  padding: const EdgeInsets.all(Space.page),
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/templates/draft'),
                    icon: const Icon(Icons.auto_awesome),
                    label: const Text('Draft Push / Pull / Legs from history'),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _createTemplate(BuildContext context, WidgetRef ref) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => const _CreateRoutineDialog(),
    );
    if (result == null) return;
    final id = await ref
        .read(templateRepositoryProvider)
        .createTemplate(name: result, splitType: SplitType.custom);
    if (context.mounted) context.push('/templates/$id');
  }
}

class _RoutineTile extends ConsumerWidget {
  const _RoutineTile({
    super.key,
    required this.plan,
    required this.leading,
    required this.menu,
    required this.onMenu,
  });

  final RoutinePlan plan;
  final Widget leading;
  final Map<String, String> menu;
  final ValueChanged<String> onMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = plan.items.length;
    return ListTile(
      minTileHeight: Tap.button + 8,
      contentPadding: const EdgeInsets.only(left: Space.s, right: Space.xs),
      leading: leading,
      title: Text(plan.name),
      subtitle: Text('$n exercise${n == 1 ? '' : 's'}'),
      onTap: () => context.push('/templates/${plan.id}'),
      trailing: PopupMenuButton<String>(
        onSelected: (v) {
          if (v == 'delete') {
            _confirmDelete(context, ref);
          } else {
            onMenu(v);
          }
        },
        itemBuilder: (_) => [
          for (final MapEntry(:key, :value) in menu.entries)
            PopupMenuItem(value: key, child: Text(value)),
          const PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete routine?'),
        content: Text(
          '“${plan.name}” and its exercise list will be removed. '
          'Past workouts are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(templateRepositoryProvider).deleteTemplate(plan.id);
    }
  }
}

class _CreateRoutineDialog extends StatefulWidget {
  const _CreateRoutineDialog();

  @override
  State<_CreateRoutineDialog> createState() => _CreateRoutineDialogState();
}

class _CreateRoutineDialogState extends State<_CreateRoutineDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New routine'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          labelText: 'Name',
          hintText: 'e.g. Push',
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: _submit,
          child: const Text('Create'),
        ),
      ],
    );
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, name);
  }
}
