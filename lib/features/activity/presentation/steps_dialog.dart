import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../nutrition/domain/serving.dart' show parseLocaleNumber;
import 'activity_providers.dart';

/// A typed step count: 0–100,000 (commas/spaces ignored). Null otherwise.
int? parseSteps(String text) {
  final v = parseLocaleNumber(text.replaceAll(RegExp(r'[\s,.]'), ''));
  if (v == null || v < 0 || v > 100000) return null;
  return v.round();
}

/// Enter (or correct) the step count for any past [day]. Saving replaces
/// that day's number (one per day).
Future<void> editStepsForDay(
  BuildContext context,
  WidgetRef ref,
  DateTime day, {
  int? current,
}) async {
  final controller = TextEditingController(text: current?.toString() ?? '');
  final steps = await showDialog<int>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setState) {
        final value = parseSteps(controller.text);
        return AlertDialog(
          title: Text('Steps · ${DateFormat('EEE, d MMM').format(day)}'),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              suffixText: 'steps',
              errorText: controller.text.isEmpty || value != null
                  ? null
                  : 'Enter 0 to 100,000',
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (value != null) Navigator.pop(dialogContext, value);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: value == null
                  ? null
                  : () => Navigator.pop(dialogContext, value),
              child: const Text('Save'),
            ),
          ],
        );
      },
    ),
  );
  if (steps == null) return;
  await ref.read(activityRepositoryProvider).saveSteps(day, steps);
}
