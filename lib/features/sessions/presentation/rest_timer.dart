import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/notifications/rest_notifications.dart';

/// Snapshot of the running rest timer. `null` state means no timer active.
class RestTimerState {
  const RestTimerState({required this.remaining, required this.total});

  /// Seconds left.
  final int remaining;

  /// Seconds the timer started with (for progress rendering).
  final int total;

  double get progress => total == 0 ? 0 : remaining / total;
}

/// Drives the in-app rest countdown and fires a notification when it hits zero.
class RestTimerController extends Notifier<RestTimerState?> {
  Timer? _timer;

  @override
  RestTimerState? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  void start(int seconds) {
    _timer?.cancel();
    if (seconds <= 0) {
      state = null;
      return;
    }
    state = RestTimerState(remaining: seconds, total: seconds);
    // First rest of the run: ask for notification permission now (not at
    // app launch), so "Rest over" can alert you with the phone locked.
    unawaited(RestNotifications.instance.ensurePermission());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final current = state;
      if (current == null) return;
      final next = current.remaining - 1;
      if (next <= 0) {
        _timer?.cancel();
        state = null;
        RestNotifications.instance.notifyRestOver();
      } else {
        state = RestTimerState(remaining: next, total: current.total);
      }
    });
  }

  /// Changes the current countdown by [seconds]: +15 / −15 buttons. Never
  /// drops below 1 s (let it finish, or tap Skip).
  void extend(int seconds) {
    final current = state;
    if (current == null) return;
    final remaining = current.remaining + seconds < 1
        ? 1
        : current.remaining + seconds;
    final total = current.total + seconds < remaining
        ? remaining
        : current.total + seconds;
    state = RestTimerState(remaining: remaining, total: total);
  }

  void skip() {
    _timer?.cancel();
    state = null;
    RestNotifications.instance.cancelRest();
  }
}

final restTimerProvider =
    NotifierProvider<RestTimerController, RestTimerState?>(
      RestTimerController.new,
    );
