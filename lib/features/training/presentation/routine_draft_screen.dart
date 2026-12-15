import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/reason_text.dart';
import '../domain/routine_drafter.dart';
import 'training_providers.dart';

/// Review Push / Pull / Legs routines drafted from your own history, untick
/// anything you don't want, and save them as your rotation.
class RoutineDraftScreen extends ConsumerStatefulWidget {
  const RoutineDraftScreen({super.key});

  @override
  ConsumerState<RoutineDraftScreen> createState() => _RoutineDraftScreenState();
}

class _RoutineDraftScreenState extends ConsumerState<RoutineDraftScreen> {
  final _excluded = <SplitDay, Set<int>>{
    for (final d in SplitDay.values) d: <int>{},
  };
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loading = ref.watch(sessionRecordsProvider).isLoading;
    final drafts = [
      for (final d in ref.watch(routineDraftsProvider))
        if (d.items.isNotEmpty) d,
    ];
    final kept = drafts
        .where(
          (d) => d.items.any((i) => !_excluded[d.day]!.contains(i.exercise.id)),
        )
        .length;

    return Scaffold(
      appBar: AppBar(title: const Text('Draft routines')),
      bottomNavigationBar: drafts.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(Space.page),
                child: FilledButton(
                  onPressed: _saving || kept == 0 ? null : () => _save(drafts),
                  child: Text('Save $kept routine${kept == 1 ? '' : 's'}'),
                ),
              ),
            ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : drafts.isEmpty
          ? const EmptyState(
              icon: Icons.history,
              title: 'Not enough history yet',
              message:
                  'Finish a few workouts first, or create routines '
                  'by hand from the Routines screen.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                Space.page,
                Space.s,
                Space.page,
                Space.xl,
              ),
              children: [
                const ReasonText(
                  'Built from your recent workouts: each day keeps the '
                  'exercises you did in at least 30% of those sessions, in '
                  'your usual order, with your usual number of sets. Rep '
                  'ranges: compounds 6–10, isolation 10–15, unless you '
                  'usually train higher. Untick anything you don\'t want — '
                  'you can edit everything later.',
                ),
                const SizedBox(height: Space.l),
                for (final d in drafts) ...[
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: Space.m),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.l,
                            ),
                            child: Text(
                              d.day.title,
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              Space.l,
                              0,
                              Space.l,
                              Space.s,
                            ),
                            child: ReasonText(
                              'From ${d.sessionCount} of your '
                              '${d.day.title} sessions',
                            ),
                          ),
                          for (final i in d.items)
                            CheckboxListTile(
                              value: !_excluded[d.day]!.contains(i.exercise.id),
                              onChanged: (v) => setState(() {
                                if (v == true) {
                                  _excluded[d.day]!.remove(i.exercise.id);
                                } else {
                                  _excluded[d.day]!.add(i.exercise.id);
                                }
                              }),
                              title: Text(i.exercise.name),
                              subtitle: Text(
                                '${i.targetSets} × ${i.repMin}–${i.repMax} · '
                                'rest ${_rest(i.restSec)} · in '
                                '${(i.share * 100).round()}% of '
                                '${d.day.title} days'
                                '${i.rangeWhy == null ? '' : ' · ${i.rangeWhy}'}',
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.section),
                ],
              ],
            ),
    );
  }

  String _rest(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  Future<void> _save(List<DraftRoutine> drafts) async {
    setState(() => _saving = true);
    await ref
        .read(trainingRepositoryProvider)
        .saveDrafts(drafts, excluded: _excluded);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Routines saved — Today now shows your next workout'),
      ),
    );
    context.pop();
  }
}
