import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import '../../../core/utils/enum_label.dart';
import '../domain/bmi.dart';
import 'body_providers.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/section_card.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _height = TextEditingController();
  Sex? _sex;
  DateTime? _birthDate;
  Experience? _experience;
  Goal? _goal;
  Unit _unit = Unit.kg;
  ActivityLevel? _activityLevel;
  bool _hydrated = false;

  @override
  void dispose() {
    _height.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = ref.watch(profileProvider).valueOrNull;
    final latest = ref.watch(latestMetricProvider).valueOrNull;
    final metrics = ref.watch(bodyMetricsProvider).valueOrNull ?? const [];

    if (!_hydrated && profile != null) {
      _hydrated = true;
      if (profile.heightCm != null) _height.text = '${profile.heightCm}';
      _sex = profile.sex;
      _birthDate = profile.birthDate;
      _experience = profile.experience;
      _goal = profile.goal;
      _unit = profile.unitPref ?? Unit.kg;
      _activityLevel = profile.activityLevel;
    }

    final heightCm = double.tryParse(_height.text.trim());
    final bmi = computeBmi(weightKg: latest?.weight, heightCm: heightCm);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Body & goals'),
        actions: [
          IconButton(
            tooltip: 'Backup & restore',
            icon: const Icon(Icons.backup_outlined),
            onPressed: () => context.push('/backup'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/body/log'),
        icon: const Icon(Icons.monitor_weight_outlined),
        label: const Text('Log weight'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.l,
          Space.l,
          Space.l,
          Space.xxl * 3,
        ),
        children: [
          // ── Current stats card ──
          SectionCard(
            child: Row(
              children: [
                _Stat(
                  label: 'Weight',
                  value: latest?.weight != null ? '${latest!.weight} kg' : '—',
                ),
                _Stat(
                  label: 'BMI',
                  value: bmi != null ? bmi.toStringAsFixed(1) : '—',
                  hint: bmi != null ? bmiCategory(bmi) : 'add height + weight',
                ),
                _Stat(label: 'Logs', value: '${metrics.length}'),
              ],
            ),
          ),
          const SizedBox(height: Space.l),

          Text('Details', style: theme.textTheme.titleMedium),
          const SizedBox(height: Space.s),
          TextField(
            controller: _height,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Height (cm)',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}), // refresh BMI preview
          ),
          const SizedBox(height: Space.m),
          _dropdown<Sex>(
            'Sex',
            _sex,
            Sex.values,
            (s) => s.label,
            (v) => setState(() => _sex = v),
          ),
          const SizedBox(height: Space.m),
          Card(
            child: ListTile(
              title: const Text('Birth date'),
              subtitle: Text(
                _birthDate == null
                    ? 'Not set'
                    : DateFormat.yMMMd().format(_birthDate!),
              ),
              trailing: const Icon(Icons.edit_calendar),
              onTap: _pickBirthDate,
            ),
          ),
          const SizedBox(height: Space.m),
          _dropdown<Experience>(
            'Experience',
            _experience,
            Experience.values,
            (e) => e.label,
            (v) => setState(() => _experience = v),
          ),
          const SizedBox(height: Space.m),
          _dropdown<Goal>(
            'Goal',
            _goal,
            Goal.values,
            (g) => g.label,
            (v) => setState(() => _goal = v),
          ),
          const SizedBox(height: Space.m),
          _dropdown<ActivityLevel>(
            'Daily activity (outside training)',
            _activityLevel,
            ActivityLevel.values,
            (a) => a.label,
            (v) => setState(() => _activityLevel = v),
          ),
          // Unit picker hidden: the app is kg-only for now (lb isn't fully
          // supported). A stored preference is kept as-is, never deleted.
          const SizedBox(height: Space.l),
          FilledButton(onPressed: _save, child: const Text('Save profile')),
          const SizedBox(height: Space.xl),

          // ── Weight history ──
          Text('Weight & measurement log', style: theme.textTheme.titleMedium),
          const SizedBox(height: Space.s),
          if (metrics.isEmpty)
            Text(
              'No entries yet. Tap “Log weight”.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.outline,
              ),
            )
          else
            for (final m in metrics)
              Dismissible(
                key: ValueKey(m.id),
                direction: DismissDirection.endToStart,
                background: Container(
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: Space.l),
                  color: theme.colorScheme.errorContainer,
                  child: const Icon(Icons.delete_outline),
                ),
                onDismissed: (_) =>
                    ref.read(bodyRepositoryProvider).deleteMetric(m.id),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(m.weight != null ? '${m.weight} kg' : 'Measured'),
                  subtitle: Text(_subtitle(m)),
                  trailing: Text(
                    DateFormat.MMMd().format(m.date),
                    style: theme.textTheme.labelMedium,
                  ),
                ),
              ),
        ],
      ),
    );
  }

  String _subtitle(BodyMetric m) {
    final parts = <String>[];
    void add(String k, double? v) {
      if (v != null) parts.add('$k $v');
    }

    add('chest', m.chest);
    add('waist', m.waist);
    add('arms', m.arms);
    add('thighs', m.thighs);
    add('calves', m.calves);
    return parts.isEmpty
        ? DateFormat.yMMMEd().format(m.date)
        : parts.join(' · ');
  }

  Widget _dropdown<T>(
    String label,
    T? value,
    List<T> values,
    String Function(T) labelOf,
    ValueChanged<T?> onChanged,
  ) => DropdownButtonFormField<T>(
    initialValue: value,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    items: [
      for (final v in values)
        DropdownMenuItem(value: v, child: Text(labelOf(v))),
    ],
    onChanged: onChanged,
  );

  Future<void> _pickBirthDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(2000),
      firstDate: DateTime(1930),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  Future<void> _save() async {
    await ref
        .read(bodyRepositoryProvider)
        .saveProfile(
          heightCm: double.tryParse(_height.text.trim()),
          sex: _sex,
          birthDate: _birthDate,
          experience: _experience,
          goal: _goal,
          unitPref: _unit,
          activityLevel: _activityLevel,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Profile saved')));
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.hint});

  final String label;
  final String value;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(value, style: theme.textTheme.titleLarge),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
          if (hint != null)
            Text(
              hint!,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
        ],
      ),
    );
  }
}
