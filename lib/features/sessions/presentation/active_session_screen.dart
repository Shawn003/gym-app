import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/database/enums.dart';
import '../domain/session_view.dart';
import '../domain/superset.dart';
import 'rest_timer.dart';
import 'session_providers.dart';
import 'widgets/exercise_log_card.dart';
import 'widgets/rest_timer_bar.dart';
import '../../../core/theme/tokens.dart';

class ActiveSessionScreen extends ConsumerWidget {
  const ActiveSessionScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncSession = ref.watch(sessionProvider(sessionId));
    final asyncItems = ref.watch(sessionItemsProvider(sessionId));
    final session = asyncSession.valueOrNull;
    final unit = session?.unitSnapshot ?? Unit.kg;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout'),
        bottom: session == null
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(40),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(
                      left: Space.s,
                      bottom: Space.s,
                    ),
                    child: TextButton.icon(
                      onPressed: () =>
                          _editDate(context, ref, session.startedAt),
                      icon: const Icon(Icons.event, size: 18),
                      label: Text(
                        DateFormat.yMMMEd().format(session.startedAt),
                      ),
                    ),
                  ),
                ),
              ),
        actions: [
          TextButton.icon(
            onPressed: () => _finish(context, ref),
            icon: const Icon(Icons.check),
            label: const Text('Finish'),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'notes') _editNotes(context, ref, session?.notes);
              if (v == 'discard') _discard(context, ref);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'notes', child: Text('Edit notes')),
              PopupMenuItem(value: 'discard', child: Text('Discard workout')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await context.push('/session/$sessionId/add');
          // Ensure any exercises added on the picker show immediately on return.
          ref.invalidate(sessionItemsProvider(sessionId));
        },
        icon: const Icon(Icons.add),
        label: const Text('Exercise'),
      ),
      bottomNavigationBar: const RestTimerBar(),
      body: asyncItems.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (items) {
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(Space.xxl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_task,
                      size: 48,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                    const SizedBox(height: Space.m),
                    Text(
                      'No exercises yet.\nTap “Exercise” to add one.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              Space.m,
              Space.s,
              Space.m,
              Space.xxl * 3,
            ),
            children: _buildCards(ref, items, unit),
          );
        },
      ),
    );
  }

  /// One card per exercise; the exercises of a superset are framed together.
  List<Widget> _buildCards(
    WidgetRef ref,
    List<SessionItemView> items,
    Unit unit,
  ) {
    final groups = [for (final v in items) v.item.supersetGroup];
    final slots = supersetSlots(groups);

    Future<void> save(List<int?> updated) async {
      final changed = <int, int?>{
        for (var i = 0; i < items.length; i++)
          if (updated[i] != groups[i]) items[i].item.id: updated[i],
      };
      if (changed.isEmpty) return;
      await ref.read(sessionRepositoryProvider).setSupersetGroups(changed);
    }

    Widget card(int i) {
      final slot = slots[i];
      String? next;
      if (slot != null) {
        // After the last one, the next round starts back at the first.
        next = items[slot.isLast ? i - slot.position : i + 1].exercise.name;
      }
      return ExerciseLogCard(
        key: ValueKey(items[i].item.id),
        sessionId: sessionId,
        item: items[i].item,
        exercise: items[i].exercise,
        unit: unit,
        superset: slot,
        nextInRound: next,
        onLinkNext: i + 1 < items.length
            ? () => save(linkWithNext(groups, i))
            : null,
        onUnlink: slot == null ? null : () => save(unlink(groups, i)),
      );
    }

    final out = <Widget>[];
    var i = 0;
    while (i < items.length) {
      final slot = slots[i];
      if (slot == null) {
        out.add(card(i));
        i++;
        continue;
      }
      out.add(
        SupersetFrame(
          key: ValueKey('superset-${items[i].item.id}'),
          letter: slot.letter,
          lastLabel: '${slot.letter}${slot.size}',
          children: [for (var k = i; k < i + slot.size; k++) card(k)],
        ),
      );
      i += slot.size;
    }
    return out;
  }

  Future<void> _editDate(
    BuildContext context,
    WidgetRef ref,
    DateTime current,
  ) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2015),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    await ref
        .read(sessionRepositoryProvider)
        .updateSessionDate(sessionId, picked);
  }

  Future<void> _editNotes(
    BuildContext context,
    WidgetRef ref,
    String? current,
  ) async {
    final controller = TextEditingController(text: current ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Workout notes'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 4,
          decoration: const InputDecoration(
            hintText: 'How did it go? Any tweaks for next time?',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result == null) return;
    await ref
        .read(sessionRepositoryProvider)
        .updateNotes(sessionId, result.isEmpty ? null : result);
  }

  Future<void> _finish(BuildContext context, WidgetRef ref) async {
    ref.read(restTimerProvider.notifier).skip();
    await ref.read(sessionRepositoryProvider).finishSession(sessionId);
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Workout saved 🎉')));
    context.go('/');
  }

  Future<void> _discard(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Discard workout?'),
        content: const Text('This session and its sets will be deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    ref.read(restTimerProvider.notifier).skip();
    await ref.read(sessionRepositoryProvider).deleteSession(sessionId);
    if (context.mounted) context.go('/');
  }
}
