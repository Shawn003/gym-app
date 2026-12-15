import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/database/database.dart';
import '../../../../core/database/enums.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/utils/date_x.dart';
import '../../../../core/utils/enum_label.dart';
import '../../../../core/widgets/reason_text.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../nutrition/domain/nutrition_totals.dart';
import '../../../nutrition/domain/serving.dart';
import '../../../nutrition/presentation/nutrition_providers.dart';
import '../../../nutrition/presentation/widgets/add_food_sheet.dart';
import '../today_providers.dart';

/// Today's calories and protein vs target, with fast logging: recent and
/// frequent foods, copy yesterday's meal, quick-add, and a reminder for foods
/// whose calories are still unknown.
class FoodTodayCard extends ConsumerWidget {
  const FoodTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final entries = ref.watch(todayEntriesProvider).valueOrNull ?? const [];
    final totals = sumEntries(entries);
    final unknown = anyUnknownCalories(entries);
    final targets = ref.watch(todayTargetsProvider);
    final recent = ref.watch(recentFoodsProvider);
    final frequent = ref.watch(frequentFoodsProvider);
    final missing =
        ref.watch(foodsMissingCaloriesProvider).valueOrNull ?? const [];
    final yesterday =
        ref.watch(yesterdayEntriesProvider).valueOrNull ?? const [];
    final yesterdayMeals = {for (final e in yesterday) e.entry.mealType};
    final today = DateTime.now().startOfDay;

    return SectionCard(
      icon: Icons.restaurant_outlined,
      title: 'Food',
      trailing: TextButton(
        onPressed: () {
          ref.read(selectedDiaryDateProvider.notifier).setDate(today);
          context.push('/nutrition');
        },
        child: const Text('Diary'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Progress(
            label: 'Calories',
            value: totals.calories,
            target: targets?.calories,
            unit: 'kcal',
            plus: unknown,
            overIsBad: true,
          ),
          const SizedBox(height: Space.m),
          _Progress(
            label: 'Protein',
            value: totals.proteinG,
            target: targets?.proteinG,
            unit: 'g',
          ),
          const SizedBox(height: Space.s),
          ReasonText(
            targets == null
                ? 'Add height, birth date, sex and activity in Profile → Body & '
                      'goals to get calorie and protein targets.'
                : targets.reason,
          ),
          for (final w in ref.watch(cutWarningsProvider))
            Container(
              margin: const EdgeInsets.only(top: Space.s),
              padding: const EdgeInsets.all(Space.m),
              decoration: BoxDecoration(
                color: StatusColors.of(context).bad.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(Radii.m),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    w.title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: StatusColors.of(context).bad,
                    ),
                  ),
                  const SizedBox(height: Space.xxs),
                  ReasonText(w.reason),
                ],
              ),
            ),
          if (unknown)
            Padding(
              padding: const EdgeInsets.only(top: Space.xs),
              child: ReasonText(
                'Some foods today have no calories, so the total is a '
                'minimum (shown with +).',
                color: StatusColors.of(context).warn,
              ),
            ),
          const SizedBox(height: Space.m),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, Tap.min),
                ),
                onPressed: () {
                  ref.read(selectedDiaryDateProvider.notifier).setDate(today);
                  context.push('/nutrition/add');
                },
                icon: const Icon(Icons.search),
                label: const Text('Add food'),
              ),
              OutlinedButton.icon(
                onPressed: () => _quickAdd(context, ref),
                icon: const Icon(Icons.bolt, size: 18),
                label: const Text('Quick add'),
              ),
              if (yesterdayMeals.isNotEmpty)
                PopupMenuButton<MealType>(
                  tooltip: 'Copy a meal from yesterday',
                  onSelected: (meal) async {
                    final n = await ref
                        .read(diaryRepositoryProvider)
                        .copyMeal(
                          from: today.subtract(const Duration(days: 1)),
                          to: today,
                          meal: meal,
                        );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Copied $n item${n == 1 ? '' : 's'} from '
                            'yesterday\'s ${meal.label.toLowerCase()}',
                          ),
                        ),
                      );
                    }
                  },
                  itemBuilder: (_) => [
                    for (final m in MealType.values)
                      if (yesterdayMeals.contains(m))
                        PopupMenuItem(
                          value: m,
                          child: Text('Yesterday\'s ${m.label.toLowerCase()}'),
                        ),
                  ],
                  child: IgnorePointer(
                    child: OutlinedButton.icon(
                      onPressed: () {},
                      icon: const Icon(Icons.content_copy, size: 18),
                      label: const Text('Copy yesterday'),
                    ),
                  ),
                ),
            ],
          ),
          if (recent.isNotEmpty) ...[
            const SizedBox(height: Space.m),
            _ChipRow(
              title: 'Recent',
              items: [
                for (final u in recent)
                  (food: u.food, quantity: u.lastQuantity),
              ],
            ),
          ],
          if (frequent.isNotEmpty) ...[
            const SizedBox(height: Space.s),
            _ChipRow(
              title: 'Frequent',
              items: [
                for (final u in frequent)
                  (food: u.food, quantity: u.lastQuantity),
              ],
            ),
          ],
          if (missing.isNotEmpty) ...[
            const Divider(height: Space.xl),
            Text(
              '${missing.length} food${missing.length == 1 ? '' : 's'} '
              'without calories',
              style: theme.textTheme.titleSmall,
            ),
            const ReasonText(
              'Each one makes your daily total an undercount. '
              'Tap to fill in the calories (a packet label or an estimate '
              'is fine).',
            ),
            const SizedBox(height: Space.s),
            Wrap(
              spacing: Space.s,
              runSpacing: Space.s,
              children: [
                for (final f in missing)
                  ActionChip(
                    avatar: Icon(
                      Icons.edit_outlined,
                      size: 16,
                      color: StatusColors.of(context).warn,
                    ),
                    label: Text(f.name),
                    onPressed: () => context.push('/nutrition/food/${f.id}'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _quickAdd(BuildContext context, WidgetRef ref) async {
    final result =
        await showDialog<({double kcal, double protein, String label})>(
          context: context,
          builder: (_) => const _QuickAddDialog(),
        );
    if (result == null) return;
    await ref
        .read(diaryRepositoryProvider)
        .quickAdd(
          date: DateTime.now(),
          mealType: defaultMealForHour(DateTime.now().hour),
          calories: result.kcal,
          proteinG: result.protein,
          label: result.label,
        );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({
    required this.label,
    required this.value,
    required this.target,
    required this.unit,
    this.plus = false,
    this.overIsBad = false,
  });

  final String label;
  final double value;
  final double? target;
  final String unit;
  final bool plus;
  final bool overIsBad;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = StatusColors.of(context);
    final t = target;
    final ratio = t == null || t <= 0 ? 0.0 : value / t;
    final color = t == null
        ? theme.colorScheme.primary
        : overIsBad
        ? (ratio > 1.05 ? status.bad : theme.colorScheme.primary)
        : (ratio >= 1 ? status.good : theme.colorScheme.primary);
    final left = t == null ? null : t - value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(label, style: theme.textTheme.labelLarge),
            const Spacer(),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${value.round()}${plus ? '+' : ''}',
                    style: theme.textTheme.titleMedium,
                  ),
                  TextSpan(
                    text: t == null ? ' $unit' : ' / ${t.round()} $unit',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.xs),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio.clamp(0, 1),
            minHeight: 8,
            color: color,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
        ),
        if (left != null)
          Padding(
            padding: const EdgeInsets.only(top: Space.xxs),
            child: Text(
              left >= 0
                  ? '${left.round()} $unit left'
                  : '${(-left).round()} $unit over',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

class _ChipRow extends StatelessWidget {
  const _ChipRow({required this.title, required this.items});
  final String title;
  final List<({Food food, double quantity})> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: Space.xs),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: Space.s),
            itemBuilder: (context, i) {
              final it = items[i];
              return ActionChip(
                label: Text(it.food.name),
                onPressed: () => showAddFoodSheet(
                  context,
                  it.food,
                  date: DateTime.now(),
                  quantity: it.quantity,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _QuickAddDialog extends StatefulWidget {
  const _QuickAddDialog();

  @override
  State<_QuickAddDialog> createState() => _QuickAddDialogState();
}

class _QuickAddDialogState extends State<_QuickAddDialog> {
  final _kcal = TextEditingController();
  final _protein = TextEditingController();
  final _label = TextEditingController();

  @override
  void dispose() {
    _kcal.dispose();
    _protein.dispose();
    _label.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kcal = parseLocaleNumber(_kcal.text);
    return AlertDialog(
      title: const Text('Quick add'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _kcal,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Calories',
              suffixText: 'kcal',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: Space.m),
          TextField(
            controller: _protein,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Protein (optional)',
              suffixText: 'g',
            ),
          ),
          const SizedBox(height: Space.m),
          TextField(
            controller: _label,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'What was it? (optional)',
              hintText: 'e.g. Restaurant dinner',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: kcal == null || kcal <= 0
              ? null
              : () => Navigator.pop(context, (
                  kcal: kcal,
                  protein: parseLocaleNumber(_protein.text) ?? 0,
                  label: _label.text,
                )),
          child: const Text('Add'),
        ),
      ],
    );
  }
}
