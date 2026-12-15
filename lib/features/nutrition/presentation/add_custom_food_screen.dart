import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/reason_text.dart';
import '../domain/serving.dart';
import '../data/food_library_service.dart';
import '../domain/food_library.dart';
import 'nutrition_providers.dart';

/// Create a custom food — or, with [foodId], edit one (e.g. to fill in
/// calories you didn't know when you first logged it).
///
/// Calories are required unless you explicitly tick "I don't know yet", so a
/// food can't silently end up with no calories (the old form let you leave it
/// blank, and there was no way to fix it afterwards).
class AddCustomFoodScreen extends ConsumerStatefulWidget {
  const AddCustomFoodScreen({super.key, this.foodId});

  final int? foodId;

  @override
  ConsumerState<AddCustomFoodScreen> createState() =>
      _AddCustomFoodScreenState();
}

class _AddCustomFoodScreenState extends ConsumerState<AddCustomFoodScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _servingLabel = TextEditingController(text: '100 g');
  final _calories = TextEditingController();
  final _protein = TextEditingController(text: '0');
  final _carbs = TextEditingController(text: '0');
  final _fat = TextEditingController(text: '0');
  bool _unknownCalories = false;
  bool _saving = false;
  bool _hydrated = false;

  bool get _editing => widget.foodId != null;

  @override
  void dispose() {
    for (final c in [_name, _servingLabel, _calories, _protein, _carbs, _fat]) {
      c.dispose();
    }
    super.dispose();
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  @override
  Widget build(BuildContext context) {
    if (_editing && !_hydrated) {
      final food = ref.watch(foodProvider(widget.foodId!)).valueOrNull;
      if (food == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: CircularProgressIndicator()),
        );
      }
      _hydrated = true;
      _name.text = food.name;
      _servingLabel.text = food.servingLabel;
      _calories.text = food.calories == null ? '' : _fmt(food.calories!);
      _protein.text = _fmt(food.proteinG);
      _carbs.text = _fmt(food.carbsG);
      _fat.text = _fmt(food.fatG);
    }

    final macroKcal =
        (parseLocaleNumber(_protein.text) ?? 0) * 4 +
        (parseLocaleNumber(_carbs.text) ?? 0) * 4 +
        (parseLocaleNumber(_fat.text) ?? 0) * 9;

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Edit food' : 'New food')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(Space.page),
          children: [
            if (_editing) _SourceNote(foodId: widget.foodId!, onReset: _reset),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'e.g. Chicken Biryani',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
            ),
            const SizedBox(height: Space.l),
            TextFormField(
              controller: _servingLabel,
              decoration: const InputDecoration(
                labelText: 'Nutrition is per…',
                hintText: '100 g, 1 piece, 1 plate',
                helperText: 'Use "100 g" when you can — then you log in grams',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a serving' : null,
            ),
            const SizedBox(height: Space.l),
            TextFormField(
              controller: _calories,
              enabled: !_unknownCalories,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Calories (kcal) per serving',
              ),
              onChanged: (_) => setState(() {}),
              validator: (v) {
                if (_unknownCalories) return null;
                final n = parseLocaleNumber(v ?? '');
                if (n == null) {
                  return 'Enter calories — or tick “I don\'t know yet”';
                }
                return n < 0 ? 'Can\'t be negative' : null;
              },
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _unknownCalories,
              onChanged: (v) => setState(() => _unknownCalories = v ?? false),
              title: const Text('I don\'t know the calories yet'),
              subtitle: const Text(
                'It\'ll still be logged; Today reminds you to fill it in. '
                'Until then, day totals are an undercount.',
              ),
            ),
            const SizedBox(height: Space.s),
            Row(
              children: [
                Expanded(child: _macroField('Protein (g)', _protein)),
                const SizedBox(width: Space.m),
                Expanded(child: _macroField('Carbs (g)', _carbs)),
                const SizedBox(width: Space.m),
                Expanded(child: _macroField('Fat (g)', _fat)),
              ],
            ),
            if (macroKcal > 0 &&
                _calories.text.trim().isEmpty &&
                !_unknownCalories)
              Padding(
                padding: const EdgeInsets.only(top: Space.s),
                child: Row(
                  children: [
                    Expanded(
                      child: ReasonText(
                        'From the macros: ≈${macroKcal.round()} kcal '
                        '(protein & carbs 4 kcal/g, fat 9 kcal/g).',
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(
                        () => _calories.text = macroKcal.round().toString(),
                      ),
                      child: const Text('Use it'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: Space.xl),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(
                _saving
                    ? 'Saving…'
                    : _editing
                    ? 'Save changes'
                    : 'Save food',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _macroField(String label, TextEditingController controller) {
    return TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: label),
      onChanged: (_) => setState(() {}),
      validator: (v) {
        final n = parseLocaleNumber(v ?? '');
        return (n == null || n < 0) ? 'Number' : null;
      },
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final calories = _unknownCalories
        ? null
        : parseLocaleNumber(_calories.text);
    final protein = parseLocaleNumber(_protein.text) ?? 0;
    final carbs = parseLocaleNumber(_carbs.text) ?? 0;
    final fat = parseLocaleNumber(_fat.text) ?? 0;
    final repo = ref.read(foodRepositoryProvider);

    if (_editing) {
      await repo.updateFood(
        widget.foodId!,
        name: _name.text,
        servingLabel: _servingLabel.text,
        calories: calories,
        proteinG: protein,
        carbsG: carbs,
        fatG: fat,
      );
      if (mounted) context.pop();
      return;
    }

    final newId = await repo.addCustom(
      name: _name.text,
      servingLabel: _servingLabel.text,
      calories: calories,
      proteinG: protein,
      carbsG: carbs,
      fatG: fat,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Added "${_name.text.trim()}"')));
    // Return the new food's id so the picker can log it straight away.
    context.pop(newId);
  }
}

extension on _AddCustomFoodScreenState {
  /// Puts an imported food back to its original library values.
  Future<void> _reset(LibraryFood original) async {
    await ref
        .read(foodLibraryServiceProvider)
        .resetToLibrary(widget.foodId!, original);
    if (mounted) context.pop();
  }
}

/// For imported foods: where the numbers came from, that edits are saved as
/// your own version, and a way back to the original values.
class _SourceNote extends ConsumerWidget {
  const _SourceNote({required this.foodId, required this.onReset});
  final int foodId;
  final Future<void> Function(LibraryFood original) onReset;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final food = ref.watch(foodProvider(foodId)).valueOrNull;
    final src = librarySourceOf(food?.source);
    if (food == null || src == null) return const SizedBox.shrink();
    final edited = food.source!.startsWith('override:');
    final library = ref.watch(foodLibraryProvider).valueOrNull ?? const [];
    final original = library
        .where((l) => l.name == food.name && l.source == src)
        .firstOrNull;
    final from = switch (src) {
      'ifct2017' => 'IFCT 2017 (National Institute of Nutrition)',
      'indb2025' => 'the Indian Nutrient Databank (INDB)',
      _ => 'a typical-value ESTIMATE',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.l),
      child: Container(
        padding: const EdgeInsets.all(Space.m),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(Radii.m),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ReasonText(
              edited
                  ? 'Your edited version of a food from $from. Imports never '
                        'change it.'
                  : 'Values per 100 g from $from. If anything looks wrong, '
                        'change it — it\'s saved as your own version.',
            ),
            if (edited && original != null)
              TextButton(
                onPressed: () => onReset(original),
                child: Text(
                  'Reset to original '
                  '(${original.kcal.round()} kcal per 100 g)',
                ),
              ),
          ],
        ),
      ),
    );
  }
}
