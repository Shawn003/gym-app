import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/enums.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../body/domain/bmi.dart';
import '../../body/presentation/body_providers.dart';
import '../../exercises/presentation/exercise_providers.dart';

/// Profile tab: your body numbers at a glance, then settings.
class ProfileHubScreen extends ConsumerWidget {
  const ProfileHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(profileProvider).valueOrNull;
    final latest = ref.watch(latestMetricProvider).valueOrNull;
    final bmi = computeBmi(
      weightKg: latest?.weight,
      heightCm: profile?.heightCm,
    );
    final review = ref.watch(reviewQueueProvider);
    final mode = profile?.themeMode ?? AppThemeMode.dark;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.page,
          Space.s,
          Space.page,
          Space.xxl,
        ),
        children: [
          SectionCard(
            child: Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: 'Latest weight',
                    value: latest?.weight?.toStringAsFixed(1) ?? '—',
                    unit: latest?.weight == null ? null : 'kg',
                  ),
                ),
                Expanded(
                  child: StatTile(
                    label: 'BMI',
                    value: bmi?.toStringAsFixed(1) ?? '—',
                    caption: bmi == null
                        ? 'Add height in Body & goals'
                        : bmiCategory(bmi),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.xl),
          _Group(
            title: 'You',
            children: [
              _Tile(
                icon: Icons.accessibility_new,
                title: 'Body & goals',
                subtitle: 'Height, age, activity, goal, weight log',
                onTap: () => context.push('/body'),
              ),
              _Tile(
                icon: Icons.restaurant_outlined,
                title: 'Nutrition',
                subtitle: 'Calorie & protein targets, target loss rate',
                onTap: () => context.push('/settings/nutrition'),
              ),
              _Tile(
                icon: Icons.fitness_center,
                title: 'Training',
                subtitle: 'Phase, steps goal and weight jumps',
                onTap: () => context.push('/settings/training'),
              ),
            ],
          ),
          _Group(
            title: 'App',
            children: [
              ListTile(
                minTileHeight: Tap.button + 8,
                leading: const Icon(Icons.dark_mode_outlined),
                title: const Text('Appearance'),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: Space.s),
                  child: SegmentedButton<AppThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: AppThemeMode.dark,
                        label: Text('Dark'),
                      ),
                      ButtonSegment(
                        value: AppThemeMode.light,
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: AppThemeMode.system,
                        label: Text('System'),
                      ),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) =>
                        ref.read(bodyRepositoryProvider).setThemeMode(s.single),
                  ),
                ),
              ),
              _Tile(
                icon: Icons.image_search,
                title: 'Exercise pictures',
                subtitle: review.isEmpty
                    ? 'All your exercises are matched'
                    : '${review.count} to check',
                onTap: () => context.push('/exercises/review'),
              ),
              _Tile(
                icon: Icons.backup_outlined,
                title: 'Backup & restore',
                subtitle: 'Export everything to a file, or restore one',
                onTap: () => context.push('/backup'),
              ),
              _Tile(
                icon: Icons.info_outline,
                title: 'About & credits',
                subtitle: 'Data sources and licences',
                onTap: () => context.push('/about'),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          Text(
            'Everything stays on this phone. Back up regularly.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: Space.xs, bottom: Space.s),
            child: Text(
              title.toUpperCase(),
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                letterSpacing: 0.8,
              ),
            ),
          ),
          Card(
            margin: EdgeInsets.zero,
            child: Column(children: children),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    minTileHeight: Tap.button + 8,
    leading: Icon(icon),
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
