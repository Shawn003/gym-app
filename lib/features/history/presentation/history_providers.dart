import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../sessions/presentation/session_providers.dart';

/// All finished workouts, newest first.
final completedSessionsProvider = StreamProvider<List<Session>>((ref) {
  return ref.watch(sessionRepositoryProvider).watchCompletedSessions();
});

/// Every set in a given session (for the detail-screen summary).
final sessionSetsProvider = StreamProvider.family<List<WorkoutSet>, int>((
  ref,
  sessionId,
) {
  return ref.watch(sessionRepositoryProvider).watchSetsForSession(sessionId);
});
