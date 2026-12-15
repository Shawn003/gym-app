import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import '../../../core/di/providers.dart';
import '../data/session_repository.dart';
import '../domain/session_logic.dart';
import '../domain/session_view.dart';

final sessionRepositoryProvider = Provider<SessionRepository>((ref) {
  return SessionRepository(ref.watch(appDatabaseProvider));
});

/// Background job on app start: finish abandoned workouts (update-only, see
/// [SessionRepository.finishAbandonedSessions]) so they show in history.
final abandonedSessionsCleanupProvider = FutureProvider<int>((ref) {
  return ref.read(sessionRepositoryProvider).finishAbandonedSessions();
});

final sessionProvider = StreamProvider.family<Session?, int>((ref, id) {
  return ref.watch(sessionRepositoryProvider).watchSession(id);
});

final sessionItemsProvider = StreamProvider.family<List<SessionItemView>, int>((
  ref,
  sessionId,
) {
  return ref.watch(sessionRepositoryProvider).watchItems(sessionId);
});

final setsProvider = StreamProvider.family<List<WorkoutSet>, int>((
  ref,
  sessionItemId,
) {
  return ref.watch(sessionRepositoryProvider).watchSets(sessionItemId);
});

/// Argument bundle for the prefill suggestion (needs the exercise + session).
class SuggestionArg {
  const SuggestionArg({
    required this.sessionItemId,
    required this.exerciseId,
    required this.sessionId,
  });

  final int sessionItemId;
  final int exerciseId;
  final int sessionId;

  @override
  bool operator ==(Object other) =>
      other is SuggestionArg &&
      other.sessionItemId == sessionItemId &&
      other.exerciseId == exerciseId &&
      other.sessionId == sessionId;

  @override
  int get hashCode => Object.hash(sessionItemId, exerciseId, sessionId);
}

final setSuggestionProvider =
    FutureProvider.family<SetSuggestion, SuggestionArg>((ref, arg) async {
      // Re-run when this item's sets change so the prefill tracks the last set.
      ref.watch(setsProvider(arg.sessionItemId));
      final session = await ref.watch(sessionProvider(arg.sessionId).future);
      final unit = session?.unitSnapshot ?? Unit.kg;
      return ref
          .read(sessionRepositoryProvider)
          .suggestNextSet(
            sessionItemId: arg.sessionItemId,
            exerciseId: arg.exerciseId,
            currentSessionId: arg.sessionId,
            unit: unit,
          );
    });

/// The workout in progress (if any) — drives the "resume workout" bar.
final activeSessionProvider = StreamProvider<Session?>((ref) {
  return ref.watch(sessionRepositoryProvider).watchActiveSession();
});
