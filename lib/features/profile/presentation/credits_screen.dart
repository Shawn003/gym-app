import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/widgets/reason_text.dart';
import '../../../core/widgets/section_card.dart';

/// Where the app's bundled data comes from, and under what licence.
class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  static const _sources = [
    (
      title: 'free-exercise-db',
      by: 'yuhonas, derived from wrkout/exercises.json',
      licence: 'The Unlicense (public domain)',
      use:
          'Exercise pictures, muscles, equipment and instructions '
          '(~870 exercises).',
      link: 'github.com/yuhonas/free-exercise-db',
    ),
    (
      title: 'IFCT 2017 — Indian Food Composition Tables',
      by:
          'National Institute of Nutrition (ICMR), via the ifct2017 project '
          '(MIT) and Kaggle gijoe707/ifct2017',
      licence: 'Data licence not stated (official NIN data); personal use',
      use:
          '541 raw foods, per 100 g. Tapioca left out (sample far wetter '
          'than typical).',
      link: 'kaggle.com/datasets/gijoe707/ifct2017',
    ),
    (
      title: 'Indian Nutrient Databank (INDB)',
      by: 'Anuvaad INDB, via Kaggle batthulavinay/indian-food-nutrition',
      licence: 'CC BY-SA 4.0',
      use:
          '854 cooked dishes, per 100 g. Dishes with frying oil counted as '
          'eaten, or energy not matching macros, were left out.',
      link: 'kaggle.com/datasets/batthulavinay/indian-food-nutrition',
    ),
    (
      title: 'Indian Food Nutrition & Calories',
      by: 'Kaggle shadab80k',
      licence: 'CC BY-SA 4.0',
      use:
          'Kerala/South Indian dishes missing from IFCT and INDB only. '
          'Round-number estimates — labelled "estimate".',
      link:
          'kaggle.com/datasets/shadab80k/indian-food-nutrition-and-calories-dataset',
    ),
    (
      title: 'Kerala Food Items',
      by: 'Kaggle reshureshm',
      licence: 'CC0 (public domain)',
      use: 'English names of Kerala dishes, used as search aliases.',
      link: 'kaggle.com/datasets/reshureshm/kerala-food-items',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('About & credits')),
      body: ListView(
        padding: const EdgeInsets.all(Space.page),
        children: [
          const ReasonText(
            'Everything runs on this phone. The data below is bundled with the '
            'app for personal use. Hand-entered typical values (e.g. Kerala '
            'parotta, idiyappam, poori, banana chips, hard-boiled egg) are '
            'labelled "estimate". Any food can be edited — your edit then '
            'always wins.',
            maxLines: 10,
          ),
          const SizedBox(height: Space.l),
          for (final s in _sources) ...[
            SectionCard(
              title: s.title,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.by, style: theme.textTheme.bodySmall),
                  const SizedBox(height: Space.xs),
                  Text(
                    'Licence: ${s.licence}',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: Space.xs),
                  ReasonText(s.use, maxLines: 6),
                  const SizedBox(height: Space.xs),
                  SelectableText(
                    s.link,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.m),
          ],
        ],
      ),
    );
  }
}
