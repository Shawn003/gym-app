import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/database/enums.dart';
import '../../../core/utils/date_x.dart';
import '../../../core/utils/enum_label.dart';
import '../domain/diary_entry_view.dart';
import '../domain/nutrition_totals.dart';
import '../domain/nutrition_plan.dart';
import '../domain/serving.dart';
import 'nutrition_providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/section_card.dart';

class DiaryScreen extends ConsumerWidget {
  const DiaryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final date = ref.watch(selectedDiaryDateProvider);
    final entriesAsync = ref.watch(diaryEntriesProvider);
    final totals = ref.watch(diaryTotalsProvider);
    final targets = ref.watch(nutritionPlanProvider);
    final controller = ref.read(selectedDiaryDateProvider.notifier);
    final hasUnknown = anyUnknownCalories(entriesAsync.valueOrNull ?? const []);

    return Scaffold(
      appBar: AppBar(title: const Text('Nutrition diary')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/nutrition/add'),
        icon: const Icon(Icons.add),
        label: const Text('Add food'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.l,
          Space.m,
          Space.l,
          Space.xxl * 3,
        ),
        children: [
          _DateRow(date: date, controller: controller),
          const SizedBox(height: Space.m),
          _SummaryCard(
            totals: totals,
            targets: targets,
            hasUnknown: hasUnknown,
          ),
          const SizedBox(height: Space.l),
          entriesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Error: $e'),
            data: (entries) => _MealSections(entries: entries),
          ),
        ],
      ),
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({required this.date, required this.controller});

  final DateTime date;
  final SelectedDiaryDateController controller;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now().startOfDay;
    final label = date.isSameDay(today)
        ? 'Today'
        : DateFormat.yMMMEd().format(date);
    return Row(
      children: [
        IconButton(
          tooltip: 'Previous day',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => controller.shiftDays(-1),
        ),
        Expanded(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          tooltip: 'Next day',
          icon: const Icon(Icons.chevron_right),
          onPressed: date.isSameDay(today)
              ? null
              : () => controller.shiftDays(1),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.totals,
    required this.targets,
    required this.hasUnknown,
  });

  final NutritionTotals totals;
  final NutritionPlan? targets;
  final bool hasUnknown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (targets == null) {
      return Card(
        color: theme.colorScheme.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.all(Space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Set a calorie target', style: theme.textTheme.titleMedium),
              const SizedBox(height: Space.s),
              Text(
                'Add your height, sex, birth date, activity level and a '
                'logged bodyweight in Profile to see your daily calorie & '
                'protein target here.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
              const SizedBox(height: Space.m),
              OutlinedButton(
                onPressed: () => context.push('/body'),
                child: const Text('Go to profile'),
              ),
            ],
          ),
        ),
      );
    }

    final ratio = (totals.calories / targets!.calorieTarget)
        .clamp(0, 1.4)
        .toDouble();
    final over = totals.calories > targets!.calorieTarget;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '${totals.calories.round()}${hasUnknown ? '+' : ''}',
                style: theme.textTheme.headlineMedium,
              ),
              Text(
                ' / ${targets!.calorieTarget.round()} kcal',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ],
          ),
          if (hasUnknown)
            Padding(
              padding: const EdgeInsets.only(top: Space.xs),
              child: Text(
                'Includes food logged without a known calorie value — '
                'actual total is higher.',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ),
          const SizedBox(height: Space.s),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio.clamp(0, 1),
              minHeight: 8,
              color: over ? theme.colorScheme.error : null,
            ),
          ),
          const SizedBox(height: Space.m),
          Row(
            children: [
              _Macro(
                label: 'Protein',
                value: totals.proteinG,
                target: targets!.proteinTargetG,
              ),
              _Macro(label: 'Carbs', value: totals.carbsG),
              _Macro(label: 'Fat', value: totals.fatG),
            ],
          ),
        ],
      ),
    );
  }
}

class _Macro extends StatelessWidget {
  const _Macro({required this.label, required this.value, this.target});

  final String label;
  final double value;
  final double? target;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = target != null
        ? '${value.round()} / ${target!.round()} g'
        : '${value.round()} g';
    return Expanded(
      child: Column(
        children: [
          Text(text, style: theme.textTheme.titleSmall),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        ],
      ),
    );
  }
}

class _MealSections extends StatelessWidget {
  const _MealSections({required this.entries});

  final List<DiaryEntryView> entries;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final meal in MealType.values)
          _MealSection(
            meal: meal,
            entries: entries.where((e) => e.entry.mealType == meal).toList(),
          ),
      ],
    );
  }
}

class _MealSection extends ConsumerWidget {
  const _MealSection({required this.meal, required this.entries});

  final MealType meal;
  final List<DiaryEntryView> entries;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final total = sumEntries(entries);
    final hasUnknown = anyUnknownCalories(entries);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(meal.label, style: theme.textTheme.titleSmall),
              const Spacer(),
              if (entries.isNotEmpty)
                Text(
                  '${total.calories.round()}${hasUnknown ? '+' : ''} kcal',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
            ],
          ),
          const SizedBox(height: Space.xs),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.s),
              child: Text(
                'Nothing logged.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            )
          else
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final e in entries)
                    Dismissible(
                      key: ValueKey(e.entry.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: Space.l),
                        color: theme.colorScheme.errorContainer,
                        child: const Icon(Icons.delete_outline),
                      ),
                      onDismissed: (_) => ref
                          .read(diaryRepositoryProvider)
                          .deleteEntry(e.entry.id),
                      child: _EntryTile(view: e),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One diary entry. Tap to edit the food (e.g. fill in unknown calories).
/// Flags quantities that are almost certainly grams typed as servings.
class _EntryTile extends ConsumerWidget {
  const _EntryTile({required this.view});
  final DiaryEntryView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final e = view.entry, f = view.food;
    final fix = suspiciousQuantityFix(e.quantity, f.servingLabel);
    final q = e.quantity;
    final qLabel = f.isHidden
        ? 'quick add'
        : '${q == q.roundToDouble() ? q.toInt() : q} × ${f.servingLabel}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          title: Text(f.name),
          subtitle: Text(
            f.calories == null
                ? '$qLabel · calories unknown — tap to add'
                : qLabel,
          ),
          trailing: Text(
            f.calories != null ? '${(f.calories! * q).round()} kcal' : '? kcal',
          ),
          onTap: () => context.push('/nutrition/food/${f.id}'),
        ),
        if (fix != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.s, Space.s),
            child: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(width: Space.s),
                Expanded(
                  child: Text(
                    '${qLabel.split(' ×').first} × ${f.servingLabel} is '
                    '${(q * (measuredServing(f.servingLabel)?.amount ?? 0) / 1000).toStringAsFixed(1)} kg. '
                    'Did you mean ${_n(q)} ${measuredServing(f.servingLabel)?.unit}?',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                TextButton(
                  onPressed: () => ref
                      .read(diaryRepositoryProvider)
                      .updateQuantity(e.id, fix),
                  child: const Text('Fix'),
                ),
              ],
            ),
          ),
      ],
    );
  }

  String _n(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();
}
