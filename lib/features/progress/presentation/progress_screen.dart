import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/confidence_chip.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/reason_text.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/stat_tile.dart';
import '../../analytics/domain/analytics.dart';
import '../../body/presentation/body_providers.dart';
import '../../history/presentation/history_screen.dart';
import '../../stats/presentation/stats_providers.dart';
import '../../stats/presentation/widgets/trend_chart.dart';
import '../../today/presentation/today_providers.dart';
import '../../training/domain/exercise_class.dart';
import '../../training/domain/weekly_sets.dart';
import '../../training/presentation/training_providers.dart';
import '../domain/weekly_review.dart';
import 'progress_providers.dart';
import 'weight_chart.dart';

/// Progress: Summary (honest weekly review) | Lifts | Body | Calendar.
class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: _ProgressAppBar(),
        body: TabBarView(
          children: [
            _SummaryTab(),
            _LiftsTab(),
            _BodyTab(),
            HistoryScreen(showAppBar: false),
          ],
        ),
      ),
    );
  }
}

class _ProgressAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _ProgressAppBar();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 48);

  @override
  Widget build(BuildContext context) => AppBar(
    title: const Text('Progress'),
    bottom: const TabBar(
      tabs: [
        Tab(text: 'Summary'),
        Tab(text: 'Lifts'),
        Tab(text: 'Body'),
        Tab(text: 'Calendar'),
      ],
    ),
  );
}

const _pad = EdgeInsets.fromLTRB(Space.page, Space.l, Space.page, Space.xxl);

// ── Summary ──────────────────────────────────────────────────────────────

class _SummaryTab extends ConsumerWidget {
  const _SummaryTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final status = StatusColors.of(context);
    final r = ref.watch(weeklyReviewProvider);
    final warnings = ref.watch(cutWarningsProvider);
    final consistency = workoutsPerWeek(ref.watch(sessionDatesProvider));

    return ListView(
      padding: _pad,
      children: [
        SectionCard(
          icon: Icons.insights,
          title: 'Last 7 days',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(r.headline, style: theme.textTheme.titleMedium),
              const SizedBox(height: Space.s),
              for (final a in r.adherence)
                Padding(
                  padding: const EdgeInsets.only(bottom: Space.xs),
                  child: Text('• $a', style: theme.textTheme.bodyMedium),
                ),
            ],
          ),
        ),
        for (final w in warnings) ...[
          const SizedBox(height: Space.section),
          SectionCard(
            icon: Icons.warning_amber_rounded,
            title: w.title,
            child: ReasonText(w.reason),
          ),
        ],
        if (r.changes.isNotEmpty) ...[
          const SizedBox(height: Space.section),
          SectionCard(
            icon: Icons.tune,
            title: 'What to change',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final c in r.changes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Space.s),
                    child: Text('• $c', style: theme.textTheme.bodyMedium),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: Space.section),
        _LiftGroup(
          title: 'Went up',
          items: r.up,
          color: status.good,
          icon: Icons.trending_up,
        ),
        _LiftGroup(
          title: 'Held',
          items: r.held,
          color: status.good,
          icon: Icons.trending_flat,
        ),
        _LiftGroup(
          title: 'Needs attention',
          items: r.down,
          color: status.warn,
          icon: Icons.trending_down,
        ),
        TrendChartCard(
          title: 'Workouts per week',
          subtitle: 'Consistency beats intensity in a cut',
          points: consistency,
          emptyHint: 'Finish a workout to start this chart.',
        ),
      ],
    );
  }
}

class _LiftGroup extends StatelessWidget {
  const _LiftGroup({
    required this.title,
    required this.items,
    required this.color,
    required this.icon,
  });
  final String title;
  final List<LiftChange> items;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.section),
      child: SectionCard(
        icon: icon,
        title: '$title (${items.length})',
        child: Column(
          children: [
            for (final i in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Space.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 6, right: Space.s),
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${i.name}  ',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(
                              text: i.detail,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Lifts ────────────────────────────────────────────────────────────────

class _LiftsTab extends ConsumerWidget {
  const _LiftsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final volume = ref.watch(weeklyVolumeProvider);
    final prs = [...ref.watch(exercisePrsProvider)]
      ..sort((a, b) => b.totalSets.compareTo(a.totalSets));

    if (prs.isEmpty) {
      return const EmptyState(
        icon: Icons.emoji_events_outlined,
        title: 'No lifts yet',
        message:
            'Finish a workout and your best sets, estimated 1RMs and '
            'weekly volume appear here.',
      );
    }
    return ListView(
      padding: _pad,
      children: [
        SectionCard(
          icon: Icons.stacked_bar_chart,
          title: 'Hard sets per week',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ReasonText(
                'Average of the last 4 weeks. Shaded band = '
                '10–20 sets, the range that grows or keeps muscle. Primary '
                'muscle = 1 set, helper muscle = ½.',
              ),
              const SizedBox(height: Space.m),
              for (final v in volume) _VolumeBar(v: v),
            ],
          ),
        ),
        const SizedBox(height: Space.section),
        Row(
          children: [
            Expanded(
              child: Text('Your lifts', style: theme.textTheme.titleLarge),
            ),
            TextButton(
              onPressed: () => context.push('/prs'),
              child: const Text('All records'),
            ),
          ],
        ),
        const ReasonText(
          'Most-trained first. Tap for the 1RM chart, last '
          'sessions and how-to.',
        ),
        const SizedBox(height: Space.s),
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: [
              for (final p in prs.take(25))
                ListTile(
                  title: Text(p.exerciseName),
                  subtitle: Text(
                    'Best ${fmtKg(p.bestE1rm.weight)} kg × ${p.bestE1rm.reps} · '
                    '${p.totalSets} sets logged',
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${p.bestE1rm.e1rm.round()} kg',
                        style: theme.textTheme.titleMedium,
                      ),
                      Text('est. 1RM', style: theme.textTheme.labelSmall),
                    ],
                  ),
                  onTap: () => context.push('/exercises/${p.exerciseId}'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _VolumeBar extends StatelessWidget {
  const _VolumeBar({required this.v});
  final MuscleVolume v;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = StatusColors.of(context);
    const max = 26.0;
    final color = switch (v.status) {
      VolumeStatus.ok => s.good,
      _ => v.isFar ? s.bad : s.warn,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: Row(
        children: [
          SizedBox(
            width: 88,
            child: Text(v.muscle.label, style: theme.textTheme.bodySmall),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                final w = c.maxWidth;
                return SizedBox(
                  height: 14,
                  child: Stack(
                    children: [
                      Positioned(
                        left: w * 10 / max,
                        width: w * 10 / max,
                        top: 0,
                        bottom: 0,
                        child: Container(color: s.good.withValues(alpha: 0.15)),
                      ),
                      Container(
                        width: w * (v.setsPerWeek / max).clamp(0.0, 1.0),
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          SizedBox(
            width: 40,
            child: Text(
              v.setsPerWeek.toStringAsFixed(v.setsPerWeek < 10 ? 1 : 0),
              textAlign: TextAlign.end,
              style: theme.textTheme.labelMedium,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Body ─────────────────────────────────────────────────────────────────

class _BodyTab extends ConsumerWidget {
  const _BodyTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trend = ref.watch(weightTrendProvider);
    final rate = trend.weeklyChangeKg;
    return ListView(
      padding: _pad,
      children: [
        SectionCard(
          icon: Icons.monitor_weight_outlined,
          title: 'Bodyweight',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: '7-day avg',
                      value: trend.average7?.toStringAsFixed(1) ?? '—',
                      unit: trend.average7 == null ? null : 'kg',
                    ),
                  ),
                  Expanded(
                    child: StatTile(
                      label: 'Per week',
                      value: rate == null
                          ? '—'
                          : '${rate > 0 ? '+' : ''}${rate.toStringAsFixed(2)}',
                      unit: rate == null ? null : 'kg',
                      caption: trend.weeklyChangePct == null
                          ? null
                          : '${trend.weeklyChangePct!.toStringAsFixed(2)}% '
                                'of bodyweight',
                    ),
                  ),
                  Expanded(
                    child: StatTile(
                      label: 'Weigh-ins',
                      value: '${trend.days.length}',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.l),
              WeightChart(days: trend.days),
              const SizedBox(height: Space.s),
              ReasonText(trend.reason),
              const SizedBox(height: Space.xs),
              ConfidenceNote(trend.sufficiency),
            ],
          ),
        ),
        const SizedBox(height: Space.section),
        SectionCard(
          icon: Icons.straighten,
          title: 'Measurements & full log',
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push('/body'),
          child: const ReasonText(
            'Waist, chest, arms… a shrinking waist with steady lifts is the '
            'clearest sign you\'re losing fat, not muscle.',
          ),
        ),
      ],
    );
  }
}
