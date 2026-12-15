import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/database/database.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/current_day.dart';
import '../../activity/domain/activity.dart';
import '../../activity/presentation/activity_providers.dart';
import '../../activity/presentation/cardio_history_screen.dart';
import '../../activity/presentation/cardio_sheet.dart';
import '../../activity/presentation/steps_dialog.dart';
import '../../body/presentation/body_providers.dart';
import '../../sessions/presentation/session_providers.dart';
import 'history_providers.dart';
import 'widgets/month_calendar.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key, this.showAppBar = true});

  /// False when embedded in the Progress tab (which has its own app bar).
  final bool showAppBar;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  DateTime _month = DateTime.now();
  DateTime _selected = DateUtils.dateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // New day (app left open overnight): jump the calendar to the new today.
    ref.listen(currentDayProvider, (_, today) {
      setState(() {
        _month = today;
        _selected = today;
      });
    });
    final asyncSessions = ref.watch(completedSessionsProvider);
    final cardio =
        ref.watch(cardioHistoryProvider).valueOrNull ?? const <CardioSession>[];
    final steps =
        ref.watch(stepsHistoryProvider).valueOrNull ?? const <DaySteps>[];

    return Scaffold(
      appBar: !widget.showAppBar ? null : AppBar(title: const Text('History')),
      body: asyncSessions.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (sessions) {
          final marked = {
            for (final s in sessions) DateUtils.dateOnly(s.startedAt),
          };
          final onDay = sessions
              .where((s) => DateUtils.isSameDay(s.startedAt, _selected))
              .toList();
          final activityDays = {
            for (final c in cardio) DateUtils.dateOnly(c.date),
            for (final d in steps) DateUtils.dateOnly(d.day),
          };
          final cardioOnDay = [
            for (final c in cardio)
              if (DateUtils.isSameDay(c.date, _selected)) c,
          ];
          final stepsOnDay = steps
              .where((d) => DateUtils.isSameDay(d.day, _selected))
              .firstOrNull
              ?.steps;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(Space.m),
                child: MonthCalendar(
                  month: _month,
                  markedDays: marked,
                  activityDays: activityDays,
                  selected: _selected,
                  onSelect: (d) => setState(() => _selected = d),
                  onPrevMonth: () => setState(
                    () => _month = DateTime(_month.year, _month.month - 1),
                  ),
                  onNextMonth: () => setState(
                    () => _month = DateTime(_month.year, _month.month + 1),
                  ),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.l,
                  Space.m,
                  Space.l,
                  Space.xs,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    DateFormat.yMMMMEEEEd().format(_selected),
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.only(bottom: Space.xxl),
                  children: [
                    if (onDay.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.l,
                          vertical: Space.m,
                        ),
                        child: Text(
                          'No workouts on this day.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.outline,
                          ),
                        ),
                      ),
                    for (final s in onDay) _SessionTile(session: s),
                    _DayActivity(
                      day: _selected,
                      cardio: cardioOnDay,
                      steps: stepsOnDay,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SessionTile extends ConsumerWidget {
  const _SessionTile({required this.session});

  final Session session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final sets = ref.watch(sessionSetsProvider(session.id)).valueOrNull ?? [];
    final working = sets.where((s) => !s.isWarmup).length;

    return Dismissible(
      key: ValueKey('history-session-${session.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        color: theme.colorScheme.errorContainer,
        padding: const EdgeInsets.only(right: Space.l),
        child: Icon(
          Icons.delete_outline,
          color: theme.colorScheme.onErrorContainer,
        ),
      ),
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) =>
          ref.read(sessionRepositoryProvider).deleteSession(session.id),
      child: ListTile(
        leading: const Icon(Icons.fitness_center),
        title: Text(DateFormat.jm().format(session.startedAt)),
        subtitle: Text('$working working sets · ${sets.length} total'),
        trailing: PopupMenuButton<String>(
          onSelected: (v) async {
            if (v == 'delete' && await _confirmDelete(context)) {
              await ref
                  .read(sessionRepositoryProvider)
                  .deleteSession(session.id);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'delete', child: Text('Delete workout')),
          ],
        ),
        onTap: () => context.push('/history/session/${session.id}'),
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete workout?'),
        content: const Text(
          'This workout and all its sets will be permanently removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }
}

/// Cardio and steps for the selected calendar day — view, edit, add.
class _DayActivity extends ConsumerWidget {
  const _DayActivity({
    required this.day,
    required this.cardio,
    required this.steps,
  });

  final DateTime day;
  final List<CardioSession> cardio;
  final int? steps;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final weight = ref.watch(weightTrendProvider).average7;
    final future = DateUtils.dateOnly(
      day,
    ).isAfter(DateUtils.dateOnly(DateTime.now()));
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Divider(),
          Text('Cardio & steps', style: theme.textTheme.titleSmall),
          const SizedBox(height: Space.xs),
          for (final c in cardio) CardioEntryRow(entry: c, weightKg: weight),
          if (steps != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.directions_walk),
              title: Text(
                '${NumberFormat.decimalPattern().format(steps)} steps',
              ),
              trailing: const Icon(Icons.edit_outlined, size: 18),
              onTap: () => editStepsForDay(context, ref, day, current: steps),
            ),
          if (cardio.isEmpty && steps == null)
            Text(
              future ? 'Nothing logged yet.' : 'No cardio or steps logged.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          if (!future) ...[
            const SizedBox(height: Space.s),
            Wrap(
              spacing: Space.s,
              runSpacing: Space.xs,
              children: [
                OutlinedButton.icon(
                  onPressed: () => logCardio(context, ref, day: day),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Log cardio'),
                ),
                if (steps == null)
                  OutlinedButton.icon(
                    onPressed: () => editStepsForDay(context, ref, day),
                    icon: const Icon(Icons.directions_walk, size: 18),
                    label: const Text('Add steps'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
