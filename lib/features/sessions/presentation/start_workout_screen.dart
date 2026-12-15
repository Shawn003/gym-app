import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/enum_label.dart';
import '../../templates/presentation/template_providers.dart';
import 'start_workout.dart';

/// Configure and start a workout: pick a date (today or a past day for
/// backfilling), optionally start from a template, and snapshot bodyweight.
class StartWorkoutScreen extends ConsumerStatefulWidget {
  const StartWorkoutScreen({super.key});

  @override
  ConsumerState<StartWorkoutScreen> createState() => _StartWorkoutScreenState();
}

class _StartWorkoutScreenState extends ConsumerState<StartWorkoutScreen> {
  DateTime _date = DateTime.now();
  int? _templateId; // null = empty workout
  bool _starting = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final asyncTemplates = ref.watch(templateSummariesProvider);
    final isToday = DateUtils.isSameDay(_date, DateTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text('Start workout')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Date ──
          Card(
            child: ListTile(
              leading: const Icon(Icons.event),
              title: const Text('Date'),
              subtitle: Text(
                isToday
                    ? 'Today · ${DateFormat.yMMMEd().format(_date)}'
                    : DateFormat.yMMMEd().format(_date),
              ),
              trailing: const Icon(Icons.edit_calendar),
              onTap: _pickDate,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tip: pick a past date to log a workout you already did.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
          const SizedBox(height: 24),

          // ── Template ──
          Text('Start from', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          RadioGroup<int?>(
            groupValue: _templateId,
            onChanged: (v) => setState(() => _templateId = v),
            child: Column(
              children: [
                const RadioListTile<int?>(
                  value: null,
                  title: Text('Empty workout'),
                  subtitle: Text('Add exercises as you go'),
                ),
                asyncTemplates.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('Error: $e'),
                  data: (templates) => Column(
                    children: [
                      for (final s in templates)
                        RadioListTile<int?>(
                          value: s.template.id,
                          title: Text(s.template.name),
                          subtitle: Text(
                            '${s.template.splitType.label} · ${s.itemCount} exercises',
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _starting ? null : _start,
            icon: const Icon(Icons.play_arrow),
            label: Text(_starting ? 'Starting…' : 'Start workout'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _start() async {
    setState(() => _starting = true);
    // Replace so Back doesn't return to the setup screen.
    await startWorkout(
      context,
      ref,
      templateId: _templateId,
      date: _date,
      replace: true,
    );
    if (mounted) setState(() => _starting = false);
  }
}
