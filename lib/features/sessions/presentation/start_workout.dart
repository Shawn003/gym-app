import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/enums.dart';
import '../../body/presentation/body_providers.dart';
import 'session_providers.dart';

/// True while a workout is being created (guards against double-taps).
bool _starting = false;

/// Starts a workout (optionally from a routine) and opens it. If a workout is
/// already in progress, resumes that one instead of starting a second.
///
/// Bodyweight + unit are snapshotted from the latest weigh-in / profile.
Future<void> startWorkout(
  BuildContext context,
  WidgetRef ref, {
  int? templateId,
  DateTime? date,
  bool replace = false,
}) async {
  // A quick double-tap on Start must not create two workouts.
  if (_starting) return;
  final active = ref.read(activeSessionProvider).valueOrNull;
  if (active != null && date == null) {
    context.push('/session/${active.id}');
    return;
  }
  _starting = true;
  final int id;
  try {
    final bodyRepo = ref.read(bodyRepositoryProvider);
    final latest = await bodyRepo.latest();
    id = await ref
        .read(sessionRepositoryProvider)
        .startSession(
          templateId: templateId,
          date: date ?? DateTime.now(),
          // kg-only for now (lb isn't fully supported); a stored lb
          // preference is kept in the profile but not used.
          unit: Unit.kg,
          bodyweight: latest?.weight,
        );
  } finally {
    _starting = false;
  }
  if (!context.mounted) return;
  if (replace) {
    context.pushReplacement('/session/$id');
  } else {
    context.push('/session/$id');
  }
}
