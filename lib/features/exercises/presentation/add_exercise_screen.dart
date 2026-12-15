import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/enums.dart';
import '../../../core/utils/enum_label.dart';
import 'exercise_providers.dart';

/// Form to create a custom exercise. Requires a name and at least one primary
/// muscle; everything else has a sensible default.
class AddExerciseScreen extends ConsumerStatefulWidget {
  const AddExerciseScreen({super.key});

  @override
  ConsumerState<AddExerciseScreen> createState() => _AddExerciseScreenState();
}

class _AddExerciseScreenState extends ConsumerState<AddExerciseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();

  final Set<Muscle> _primary = {};
  final Set<Muscle> _secondary = {};
  Equipment _equipment = Equipment.barbell;
  MovementPattern _pattern = MovementPattern.isolation;
  Difficulty _difficulty = Difficulty.beginner;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New exercise')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'e.g. Incline Cable Fly',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
            ),
            const SizedBox(height: 20),
            _EnumDropdown<Equipment>(
              label: 'Equipment',
              value: _equipment,
              values: Equipment.values,
              labelOf: (e) => e.label,
              onChanged: (v) => setState(() => _equipment = v),
            ),
            const SizedBox(height: 16),
            _EnumDropdown<MovementPattern>(
              label: 'Movement pattern',
              value: _pattern,
              values: MovementPattern.values,
              labelOf: (p) => p.label,
              onChanged: (v) => setState(() => _pattern = v),
            ),
            const SizedBox(height: 16),
            _EnumDropdown<Difficulty>(
              label: 'Difficulty',
              value: _difficulty,
              values: Difficulty.values,
              labelOf: (d) => d.label,
              onChanged: (v) => setState(() => _difficulty = v),
            ),
            const SizedBox(height: 24),
            _MusclePicker(
              title: 'Primary muscles',
              selected: _primary,
              onToggle: (m) => setState(() {
                _primary.contains(m) ? _primary.remove(m) : _primary.add(m);
                _secondary.remove(m); // a muscle can't be both
              }),
            ),
            const SizedBox(height: 20),
            _MusclePicker(
              title: 'Secondary muscles (optional)',
              selected: _secondary,
              disabled: _primary,
              onToggle: (m) => setState(() {
                _secondary.contains(m)
                    ? _secondary.remove(m)
                    : _secondary.add(m);
              }),
            ),
            const SizedBox(height: 32),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save exercise'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_primary.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pick at least one primary muscle')),
      );
      return;
    }
    setState(() => _saving = true);
    final newId = await ref
        .read(exerciseRepositoryProvider)
        .addCustom(
          name: _nameController.text,
          primaryMuscles: _primary.toList(),
          secondaryMuscles: _secondary.toList(),
          equipment: _equipment,
          movementPattern: _pattern,
          difficulty: _difficulty,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Added “${_nameController.text.trim()}”')),
    );
    // Return the new exercise's id so callers (e.g. the in-workout picker) can
    // add it straight to the session/template.
    context.pop(newId);
  }
}

class _EnumDropdown<T> extends StatelessWidget {
  const _EnumDropdown({
    required this.label,
    required this.value,
    required this.values,
    required this.labelOf,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<T> values;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<T>(
      initialValue: value,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final v in values)
          DropdownMenuItem(value: v, child: Text(labelOf(v))),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}

class _MusclePicker extends StatelessWidget {
  const _MusclePicker({
    required this.title,
    required this.selected,
    required this.onToggle,
    this.disabled = const {},
  });

  final String title;
  final Set<Muscle> selected;
  final Set<Muscle> disabled;
  final void Function(Muscle) onToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in Muscle.values)
              FilterChip(
                label: Text(m.label),
                selected: selected.contains(m),
                onSelected: disabled.contains(m) ? null : (_) => onToggle(m),
              ),
          ],
        ),
      ],
    );
  }
}
