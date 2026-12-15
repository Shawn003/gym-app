import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/database/database.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/utils/enum_label.dart';
import '../../../../core/widgets/reason_text.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../activity/domain/activity.dart';
import '../../../activity/presentation/activity_providers.dart';
import '../../../activity/presentation/cardio_sheet.dart';
import '../../../body/presentation/body_providers.dart';
import '../../../nutrition/domain/serving.dart';

/// Steps (one number a day) and cardio — the cheapest extra calories in a
/// cut: they burn energy without eating into recovery from lifting.
class ActivityCard extends ConsumerStatefulWidget {
  const ActivityCard({super.key});

  @override
  ConsumerState<ActivityCard> createState() => _ActivityCardState();
}

class _ActivityCardState extends ConsumerState<ActivityCard> {
  final _steps = TextEditingController();
  bool _editing = false;

  @override
  void dispose() {
    _steps.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final week = ref.watch(stepsWeekProvider);
    final weight = ref.watch(weightTrendProvider).average7;
    final cardioToday = [
      for (final c
          in ref.watch(cardioProvider).valueOrNull ?? const <CardioSession>[])
        if (DateUtils.isSameDay(c.date, DateTime.now())) c,
    ];
    final cardioWeek = ref.watch(cardioThisWeekProvider);
    final logged = week.today != null && !_editing;
    final ratio = (week.today ?? 0) / week.target;

    return SectionCard(
      icon: Icons.directions_walk,
      title: 'Steps & cardio',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (logged)
            Row(
              children: [
                Text('${week.today}', style: theme.textTheme.headlineSmall),
                Text(
                  ' / ${week.target} steps',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Update steps',
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: () => setState(() {
                    _editing = true;
                    _steps.text = '${week.today}';
                  }),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _steps,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: 'Steps today (from your phone/watch)',
                      suffixText: 'steps',
                    ),
                    onSubmitted: (_) => _saveSteps(),
                  ),
                ),
                const SizedBox(width: Space.m),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(88, Tap.button),
                  ),
                  onPressed: _saveSteps,
                  child: const Text('Save'),
                ),
              ],
            ),
          if (logged) ...[
            const SizedBox(height: Space.xs),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ratio.clamp(0, 1),
                minHeight: 8,
                color: ratio >= 1
                    ? StatusColors.of(context).good
                    : theme.colorScheme.primary,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
          ],
          const SizedBox(height: Space.s),
          ReasonText(week.reason(weight)),
          const Divider(height: Space.xl),
          for (final c in cardioToday)
            InkWell(
              // Tap to edit the entry.
              onTap: () => editCardio(context, ref, c),
              borderRadius: BorderRadius.circular(Radii.s),
              child: Row(
                children: [
                  const Icon(Icons.favorite_border, size: 18),
                  const SizedBox(width: Space.s),
                  Expanded(
                    child: Text(
                      '${c.kind.label} · ${c.minutes} min · ${c.intensity.label.toLowerCase()}'
                      '${weight == null ? '' : ' · ≈${cardioKcal(kind: c.kind, intensity: c.intensity, minutes: c.minutes, weightKg: weight).round()} kcal'}',
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => deleteCardioWithUndo(context, ref, c),
                  ),
                ],
              ),
            ),
          if (cardioWeek.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: Space.xs),
              child: Text(
                'Last 7 days: ${cardioWeek.length} '
                '${cardioWeek.length == 1 ? 'session' : 'sessions'} · '
                '${cardioWeek.fold<int>(0, (s, c) => s + c.minutes)} min',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.xs,
            children: [
              OutlinedButton.icon(
                onPressed: () => logCardio(context, ref),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Log cardio'),
              ),
              TextButton.icon(
                onPressed: () => context.push('/cardio'),
                icon: const Icon(Icons.history, size: 18),
                label: const Text('Cardio history'),
              ),
            ],
          ),
          if (cardioToday.isNotEmpty) ...[
            const SizedBox(height: Space.xs),
            const ReasonText(
              'Calorie estimates are for context only — they aren\'t added '
              'to your food target, because the target already learns your '
              'real burn from your weight trend.',
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _saveSteps() async {
    final n = parseLocaleNumber(_steps.text)?.round();
    if (n == null || n < 0 || n > 100000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter today\'s step count')),
      );
      return;
    }
    await ref.read(activityRepositoryProvider).saveSteps(DateTime.now(), n);
    if (mounted) setState(() => _editing = false);
  }
}
