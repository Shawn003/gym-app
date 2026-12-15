import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/enums.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/reason_text.dart';
import '../../../core/widgets/section_card.dart';
import '../../activity/presentation/activity_providers.dart';
import 'training_providers.dart';

/// Phase (cut / maintain / gain) and the weight jumps double progression uses.
class TrainingSettingsScreen extends ConsumerWidget {
  const TrainingSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(progressionSettingsProvider);
    final repo = ref.read(trainingRepositoryProvider);
    final steps = ref.watch(stepsTargetProvider);

    Widget step(
      String title,
      String why,
      double value,
      void Function(double) save, {
      double delta = 0.5,
    }) => ListTile(
      minTileHeight: Tap.button + 8,
      title: Text(title),
      subtitle: Text(why),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Smaller',
            onPressed: value - delta >= 0.25 ? () => save(value - delta) : null,
            icon: const Icon(Icons.remove_circle_outline),
          ),
          SizedBox(
            width: 56,
            child: Text(
              '${value % 1 == 0 ? value.toInt() : value} kg',
              textAlign: TextAlign.center,
            ),
          ),
          IconButton(
            tooltip: 'Bigger',
            onPressed: () => save(value + delta),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Training')),
      body: ListView(
        padding: const EdgeInsets.all(Space.page),
        children: [
          SectionCard(
            title: 'Current phase',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SegmentedButton<TrainingPhase>(
                  segments: const [
                    ButtonSegment(
                      value: TrainingPhase.fatLoss,
                      label: Text('Fat loss'),
                    ),
                    ButtonSegment(
                      value: TrainingPhase.maintain,
                      label: Text('Maintain'),
                    ),
                    ButtonSegment(
                      value: TrainingPhase.gain,
                      label: Text('Gain'),
                    ),
                  ],
                  selected: {s.phase},
                  onSelectionChanged: (v) => repo.saveSettings(phase: v.single),
                ),
                const SizedBox(height: Space.s),
                const ReasonText(
                  'In fat loss, holding your lifts steady counts as success — '
                  'a flat lift is shown as “maintained ✓”, not a stall. Only a '
                  'real drop triggers a deload.',
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.section),
          SectionCard(
            title: 'Daily steps goal',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton.filledTonal(
                      tooltip: 'Lower step goal',
                      onPressed: steps > 2000
                          ? () => ref
                                .read(activityRepositoryProvider)
                                .saveStepsTarget(steps - 1000)
                          : null,
                      icon: const Icon(Icons.remove),
                    ),
                    Expanded(
                      child: Text(
                        '$steps steps',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Raise step goal',
                      onPressed: () => ref
                          .read(activityRepositoryProvider)
                          .saveStepsTarget(steps + 1000),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: Space.s),
                const ReasonText(
                  '8–10k a day is a good cut target. Raise it gradually — '
                  'walking burns calories without eating into recovery from '
                  'lifting.',
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.section),
          SectionCard(
            title: 'Weight jumps',
            padding: const EdgeInsets.symmetric(vertical: Space.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: Space.l),
                  child: ReasonText(
                    'When you hit the top of your rep range on every set, the '
                    'next target adds this much. Match your gym\'s plates and '
                    'dumbbells. A routine can override it per exercise.',
                  ),
                ),
                step(
                  'Upper-body compound',
                  'Bench, rows, overhead press',
                  s.incUpperCompound,
                  (v) => repo.saveSettings(incUpperCompound: v),
                  delta: 1.25,
                ),
                step(
                  'Lower-body compound',
                  'Squat, deadlift, leg press',
                  s.incLowerCompound,
                  (v) => repo.saveSettings(incLowerCompound: v),
                  delta: 2.5,
                ),
                step(
                  'Dumbbell',
                  'Any dumbbell or kettlebell lift',
                  s.incDumbbell,
                  (v) => repo.saveSettings(incDumbbell: v),
                ),
                step(
                  'Isolation (machine / cable)',
                  'Curls, raises, extensions',
                  s.incIsolation,
                  (v) => repo.saveSettings(incIsolation: v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
