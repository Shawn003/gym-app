import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database.dart';
import '../../../core/theme/app_theme.dart';
import '../data/food_library_service.dart';
import '../domain/food_library.dart';
import '../domain/food_search.dart';
import 'nutrition_providers.dart';
import 'widgets/add_food_sheet.dart';

/// Search + pick a food to log. Stays open so several can be added in a row,
/// mirroring the session/template exercise pickers.
class FoodPickerScreen extends ConsumerStatefulWidget {
  const FoodPickerScreen({super.key});

  @override
  ConsumerState<FoodPickerScreen> createState() => _FoodPickerScreenState();
}

class _FoodPickerScreenState extends ConsumerState<FoodPickerScreen> {
  String _query = '';

  Future<void> _createCustomFood() async {
    final newId = await context.push<int>('/nutrition/add/new');
    if (newId == null || !mounted) return;
    final food = await ref.read(foodRepositoryProvider).findById(newId);
    if (food == null || !mounted) return;
    await _showAddSheet(food);
  }

  @override
  Widget build(BuildContext context) {
    final asyncAll = ref.watch(allFoodsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add food'),
        actions: [
          TextButton.icon(
            onPressed: _createCustomFood,
            icon: const Icon(Icons.add),
            label: const Text('New'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SearchBar(
              hintText: 'Search foods',
              leading: const Icon(Icons.search),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: asyncAll.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (all) {
                // Spelling-aware search (porotta → parotta…), best sources
                // first: yours > built-in > IFCT > INDB > estimates.
                final filtered = searchFoods(_query, [
                  for (final f in all)
                    SearchableFood(
                      f,
                      f.name,
                      splitAliases(f.aliases),
                      rankOf(isCustom: f.isCustom, source: f.source),
                    ),
                ]);
                if (filtered.isEmpty) {
                  return const Center(child: Text('No matches.'));
                }
                return ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final food = filtered[i];
                    return ListTile(
                      title: Text(food.name),
                      subtitle: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: food.calories != null
                                  ? '${food.calories!.round()} kcal · '
                                        '${food.proteinG.round()} g protein per '
                                        '${food.servingLabel}'
                                  : 'Calories unknown · per ${food.servingLabel}',
                            ),
                            if (sourceLabel(food.source) case final label?)
                              TextSpan(
                                text: '  ·  $label',
                                style: TextStyle(
                                  color: label == 'estimate'
                                      ? StatusColors.of(context).warn
                                      : Theme.of(context).colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ),
                      trailing: const Icon(Icons.add_circle_outline),
                      onTap: () => _showAddSheet(food),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddSheet(Food food) async {
    final added = await showAddFoodSheet(context, food);
    if (added && mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(milliseconds: 900),
            content: Text('Added ${food.name}'),
          ),
        );
    }
  }
}
