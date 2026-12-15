import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/confidence_chip.dart';
import '../../../core/widgets/reason_text.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../body/presentation/body_providers.dart';
import '../../training/presentation/training_providers.dart';
import 'nutrition_providers.dart';

/// Fat-loss settings and how this week's targets were worked out.
class NutritionSettingsScreen extends ConsumerWidget {
  const NutritionSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).valueOrNull;
    final plan = ref.watch(nutritionPlanProvider);
    final protein = profile?.proteinPerKg ?? 1.8;
    final loss = profile?.targetLossPct ?? 0.6;
    final repo = ref.read(trainingRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Nutrition')),
      body: ListView(
        padding: const EdgeInsets.all(Space.page),
        children: [
          SectionCard(
            title: 'This week\'s targets',
            child: plan == null
                ? const ReasonText('Log a weigh-in on Today to get targets.')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: StatTile(
                              label: plan.isEstimate
                                  ? 'Calories (estimate)'
                                  : 'Calories',
                              value: plan.calorieTarget.round().toString(),
                              unit: 'kcal',
                            ),
                          ),
                          Expanded(
                            child: StatTile(
                              label: 'Protein',
                              value: plan.proteinTargetG.round().toString(),
                              unit: 'g',
                            ),
                          ),
                          Expanded(
                            child: StatTile(
                              label: 'Maintenance',
                              value: plan.maintenance.round().toString(),
                              unit: 'kcal',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.m),
                      ReasonText(plan.calorieReason, maxLines: 8),
                      const SizedBox(height: Space.xs),
                      ReasonText(plan.proteinReason),
                      const SizedBox(height: Space.s),
                      ConfidenceNote(plan.sufficiency),
                    ],
                  ),
          ),
          const SizedBox(height: Space.section),
          SectionCard(
            title: 'Target weight loss',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedButton<double>(
                  segments: const [
                    ButtonSegment(value: 0.5, label: Text('0.5%')),
                    ButtonSegment(value: 0.6, label: Text('0.6%')),
                    ButtonSegment(value: 0.75, label: Text('0.75%')),
                  ],
                  selected: {
                    [0.5, 0.6, 0.75].reduce(
                      (a, b) => (a - loss).abs() <= (b - loss).abs() ? a : b,
                    ),
                  },
                  onSelectionChanged: (v) =>
                      repo.saveNutritionSettings(targetLossPct: v.single),
                ),
                const SizedBox(height: Space.s),
                const ReasonText(
                  'Of bodyweight per week. 0.5–0.75% keeps strength and muscle '
                  'while losing fat; faster tends to cost muscle.',
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.section),
          SectionCard(
            title: 'Protein',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Slider(
                        value: protein.clamp(1.4, 2.4),
                        min: 1.4,
                        max: 2.4,
                        divisions: 10,
                        label: '${protein.toStringAsFixed(1)} g/kg',
                        onChanged: (v) => repo.saveNutritionSettings(
                          proteinPerKg: double.parse(v.toStringAsFixed(1)),
                        ),
                      ),
                    ),
                    Text('${protein.toStringAsFixed(1)} g/kg'),
                  ],
                ),
                const ReasonText(
                  '1.6–2.2 g per kg is the range shown to protect muscle in a '
                  'deficit; 1.8 is a solid default.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
