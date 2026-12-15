import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/database.dart';
import '../../../../core/database/enums.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/utils/enum_label.dart';
import '../../domain/serving.dart';
import '../nutrition_providers.dart';

/// A sensible default meal for the time of day.
MealType defaultMealForHour(int hour) {
  if (hour < 11) return MealType.breakfast;
  if (hour < 16) return MealType.lunch;
  if (hour < 19) return MealType.snack;
  return MealType.dinner;
}

/// Asks how much of [food] and which meal, then logs it on [date] (default:
/// the diary's selected day). Returns true if something was logged.
Future<bool> showAddFoodSheet(
  BuildContext context,
  Food food, {
  DateTime? date,
  double? quantity,
}) async {
  final added = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AddFoodSheet(food: food, date: date, quantity: quantity),
  );
  return added == true;
}

class _AddFoodSheet extends ConsumerStatefulWidget {
  const _AddFoodSheet({required this.food, this.date, this.quantity});

  final Food food;
  final DateTime? date;

  /// Servings to pre-fill (e.g. what you had last time).
  final double? quantity;

  @override
  ConsumerState<_AddFoodSheet> createState() => _AddFoodSheetState();
}

class _AddFoodSheetState extends ConsumerState<_AddFoodSheet> {
  late final _measured = measuredServing(widget.food.servingLabel);

  /// Household sizes (1 appam, 1 cup…). Picking one means you type a count;
  /// none picked (or none available) means grams / servings as before.
  late final _servings = servingsFor(
    widget.food.name,
    widget.food.servingLabel,
  );
  late FoodServing? _serving = widget.quantity == null && _servings.isNotEmpty
      ? _servings.first
      : null;
  late final _controller = TextEditingController(text: _initialText());
  late MealType _meal = defaultMealForHour(DateTime.now().hour);
  bool _saving = false;

  String _initialText() {
    if (_serving != null) return '1';
    final q = widget.quantity ?? 1;
    final v = _measured == null ? q : q * _measured.amount;
    return v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
  }

  /// What's typed, as servings of the food.
  double? get _quantity {
    final v = parseLocaleNumber(_controller.text);
    if (v == null || v <= 0) return null;
    final serving = _serving;
    if (serving != null) {
      return quantityForServing(
        grams: serving.grams,
        count: v,
        servingLabel: widget.food.servingLabel,
      );
    }
    return _measured == null ? v : v / _measured.amount;
  }

  void _pick(FoodServing? serving) {
    // Keep the same amount of food when switching units.
    final q = _quantity;
    setState(() {
      _serving = serving;
      if (q != null) {
        final grams = q * (_measured?.amount ?? 1);
        final v = serving == null ? grams : grams / serving.grams;
        _controller.text = v == v.roundToDouble()
            ? v.toInt().toString()
            : v.toStringAsFixed(1);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final food = widget.food;
    final servings = _quantity;
    final kcal = food.calories == null || servings == null
        ? null
        : food.calories! * servings;
    final protein = servings == null ? null : food.proteinG * servings;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.page,
        0,
        Space.page,
        Space.page + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(food.name, style: theme.textTheme.titleLarge),
          const SizedBox(height: Space.xs),
          Text(
            food.calories != null
                ? '${food.calories!.round()} kcal · ${food.proteinG.round()} g '
                      'protein per ${food.servingLabel}'
                : 'Calories unknown — it\'s logged anyway, and you can add the '
                      'calories later (Today shows a reminder).',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (_servings.isNotEmpty) ...[
            const SizedBox(height: Space.m),
            Wrap(
              spacing: Space.s,
              runSpacing: Space.s,
              children: [
                for (final sv in _servings)
                  ChoiceChip(
                    label: Text('${sv.label} (${sv.grams.round()} g)'),
                    selected: _serving == sv,
                    onSelected: (_) => _pick(sv),
                  ),
                ChoiceChip(
                  label: Text(_measured?.unit == 'ml' ? 'ml' : 'grams'),
                  selected: _serving == null,
                  onSelected: (_) => _pick(null),
                ),
              ],
            ),
          ],
          const SizedBox(height: Space.l),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: _serving != null
                        ? 'How many (${_serving!.label.replaceFirst('1 ', '')})'
                        : _measured == null
                        ? 'How many × ${food.servingLabel}'
                        : 'Amount (${_measured.unit})',
                    suffixText: _serving == null ? _measured?.unit : null,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: Space.m),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    kcal != null ? '${kcal.round()} kcal' : '? kcal',
                    style: theme.textTheme.titleMedium,
                  ),
                  if (protein != null)
                    Text(
                      '${protein.round()} g protein',
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          SegmentedButton<MealType>(
            showSelectedIcon: false,
            segments: [
              for (final m in MealType.values)
                ButtonSegment(value: m, label: Text(m.label)),
            ],
            selected: {_meal},
            onSelectionChanged: (s) => setState(() => _meal = s.first),
          ),
          const SizedBox(height: Space.l),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(Tap.button),
            ),
            onPressed: servings != null && !_saving ? _save : null,
            child: Text(_saving ? 'Adding…' : 'Add'),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final servings = _quantity;
    if (servings == null) return;
    setState(() => _saving = true);
    await ref
        .read(diaryRepositoryProvider)
        .addEntry(
          date: widget.date ?? ref.read(selectedDiaryDateProvider),
          foodId: widget.food.id,
          quantity: servings,
          mealType: _meal,
        );
    if (mounted) Navigator.of(context).pop(true);
  }
}
