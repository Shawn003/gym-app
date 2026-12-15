import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'body_providers.dart';

/// Form to log bodyweight + optional tape measurements on a chosen date.
class LogMetricsScreen extends ConsumerStatefulWidget {
  const LogMetricsScreen({super.key});

  @override
  ConsumerState<LogMetricsScreen> createState() => _LogMetricsScreenState();
}

class _LogMetricsScreenState extends ConsumerState<LogMetricsScreen> {
  DateTime _date = DateTime.now();
  final _weight = TextEditingController();
  final _chest = TextEditingController();
  final _waist = TextEditingController();
  final _arms = TextEditingController();
  final _thighs = TextEditingController();
  final _calves = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_weight, _chest, _waist, _arms, _thighs, _calves]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Log measurements')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.event),
              title: const Text('Date'),
              subtitle: Text(DateFormat.yMMMEd().format(_date)),
              trailing: const Icon(Icons.edit_calendar),
              onTap: _pickDate,
            ),
          ),
          const SizedBox(height: 16),
          _numField(_weight, 'Bodyweight (kg)'),
          const SizedBox(height: 12),
          Text(
            'Tape measurements (cm, optional)',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          _numField(_chest, 'Chest'),
          const SizedBox(height: 12),
          _numField(_waist, 'Waist'),
          const SizedBox(height: 12),
          _numField(_arms, 'Arms'),
          const SizedBox(height: 12),
          _numField(_thighs, 'Thighs'),
          const SizedBox(height: 12),
          _numField(_calves, 'Calves'),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Saving…' : 'Save'),
          ),
        ],
      ),
    );
  }

  Widget _numField(TextEditingController c, String label) => TextField(
    controller: c,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
  );

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2015),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  double? _parse(TextEditingController c) => double.tryParse(c.text.trim());

  Future<void> _save() async {
    if ([
      _weight,
      _chest,
      _waist,
      _arms,
      _thighs,
      _calves,
    ].every((c) => c.text.trim().isEmpty)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Enter at least one value')));
      return;
    }
    setState(() => _saving = true);
    await ref
        .read(bodyRepositoryProvider)
        .addMetric(
          date: _date,
          weight: _parse(_weight),
          chest: _parse(_chest),
          waist: _parse(_waist),
          arms: _parse(_arms),
          thighs: _parse(_thighs),
          calves: _parse(_calves),
        );
    if (!mounted) return;
    context.pop();
  }
}
