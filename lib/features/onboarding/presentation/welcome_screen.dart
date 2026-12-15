import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/enums.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/reason_text.dart';
import '../../../core/widgets/section_card.dart';
import '../../exercises/presentation/exercise_providers.dart';
import '../../training/presentation/training_providers.dart';
import '../domain/program_recommendation.dart';
import 'onboarding_providers.dart';

/// First run only (see [isNewUserProvider]): three quick questions, then a
/// recommended program you can start in one tap — or skip.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  int _step = 0;
  FirstGoal? _goal;
  int? _days;
  Experience? _experience;
  bool _busy = false;

  static const _steps = 4;

  Future<void> _finish(PlanChoice? choice) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(onboardingRepositoryProvider)
          .complete(
            goal: _goal?.goal,
            phase: _goal?.phase,
            experience: _experience,
            plan: choice?.plan,
            resolve: ref.read(exerciseResolverProvider),
          );
      if (!mounted || choice == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${choice.plan.name} is your plan — here\'s today'),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Keep the exercise list loaded so "Start" resolves every exercise.
    ref.watch(exerciseResolverProvider);
    final exercisesReady = ref.watch(allExercisesProvider).hasValue;

    final Widget page = switch (_step) {
      0 => _Question(
        title: 'What\'s your main goal?',
        options: [
          _Option(
            icon: Icons.local_fire_department_outlined,
            title: 'Lose fat',
            subtitle: 'Keep your strength while you cut',
            onTap: () => setState(() {
              _goal = FirstGoal.loseFat;
              _step = 1;
            }),
          ),
          _Option(
            icon: Icons.fitness_center,
            title: 'Build muscle',
            subtitle: 'More size, steady progress',
            onTap: () => setState(() {
              _goal = FirstGoal.buildMuscle;
              _step = 1;
            }),
          ),
          _Option(
            icon: Icons.trending_up,
            title: 'Get stronger',
            subtitle: 'Heavier on the big lifts',
            onTap: () => setState(() {
              _goal = FirstGoal.getStronger;
              _step = 1;
            }),
          ),
        ],
      ),
      1 => _Question(
        title: 'How many days a week can you train?',
        options: [
          for (var d = 2; d <= 6; d++)
            _Option(
              icon: Icons.calendar_today_outlined,
              title: '$d days',
              onTap: () => setState(() {
                _days = d;
                _step = 2;
              }),
            ),
        ],
      ),
      2 => _Question(
        title: 'How long have you been lifting?',
        options: [
          _Option(
            icon: Icons.emoji_people,
            title: 'New, or less than a year',
            subtitle: 'Simple programs, fewer exercises',
            onTap: () => setState(() {
              _experience = Experience.beginner;
              _step = 3;
            }),
          ),
          _Option(
            icon: Icons.sports_gymnastics,
            title: 'A year or more of steady training',
            subtitle: 'More volume and variety',
            onTap: () => setState(() {
              _experience = Experience.intermediate;
              _step = 3;
            }),
          ),
        ],
      ),
      _ => _Recommendations(
        rec: recommendProgram(
          goal: _goal!,
          days: _days!,
          experience: _experience!,
        ),
        enabled: exercisesReady && !_busy,
        onStart: _finish,
      ),
    };

    return Scaffold(
      appBar: AppBar(
        leading: _step == 0
            ? null
            : IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back),
                onPressed: _busy ? null : () => setState(() => _step--),
              ),
        title: const Text('Welcome'),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => _finish(null),
            child: const Text('Skip'),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(value: (_step + 1) / _steps),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.page,
          Space.l,
          Space.page,
          Space.xxl,
        ),
        children: [
          if (_step == 0) ...[
            Text(
              'Let\'s set up your training',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: Space.xs),
            const ReasonText(
              'Three quick questions and you\'ll have a plan. You can '
              'change anything later.',
            ),
            const SizedBox(height: Space.l),
          ],
          page,
        ],
      ),
    );
  }
}

class _Option {
  const _Option({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
}

class _Question extends StatelessWidget {
  const _Question({required this.title, required this.options});
  final String title;
  final List<_Option> options;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: theme.textTheme.titleLarge),
        const SizedBox(height: Space.m),
        for (final o in options) ...[
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              minTileHeight: Tap.button + Space.s,
              leading: Icon(o.icon, color: theme.colorScheme.primary),
              title: Text(o.title, style: theme.textTheme.titleMedium),
              subtitle: o.subtitle == null ? null : Text(o.subtitle!),
              trailing: const Icon(Icons.chevron_right),
              onTap: o.onTap,
            ),
          ),
          const SizedBox(height: Space.s),
        ],
      ],
    );
  }
}

class _Recommendations extends StatelessWidget {
  const _Recommendations({
    required this.rec,
    required this.enabled,
    required this.onStart,
  });
  final Recommendation rec;
  final bool enabled;
  final ValueChanged<PlanChoice> onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final best = rec.best;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Recommended for you', style: theme.textTheme.titleLarge),
        const SizedBox(height: Space.m),
        SectionCard(
          icon: Icons.auto_awesome,
          title: best.plan.name,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReasonText(best.why),
              const SizedBox(height: Space.s),
              Text(
                best.plan.days.map((d) => d.name).join(' → '),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: Space.m),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(Tap.button),
                ),
                onPressed: enabled ? () => onStart(best) : null,
                icon: const Icon(Icons.play_arrow),
                label: Text('Start with ${best.plan.name}'),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.l),
        Text('Other good fits', style: theme.textTheme.titleMedium),
        const SizedBox(height: Space.s),
        for (final alt in rec.alternatives) ...[
          SectionCard(
            title: alt.plan.name,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ReasonText(alt.why),
                const SizedBox(height: Space.s),
                OutlinedButton(
                  onPressed: enabled ? () => onStart(alt) : null,
                  child: Text('Start with ${alt.plan.name}'),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s),
        ],
        const SizedBox(height: Space.s),
        const ReasonText(
          'Your routines appear under Train, and Today tells you what to do '
          'each day. Weights start from what you log and progress from there.',
        ),
      ],
    );
  }
}
