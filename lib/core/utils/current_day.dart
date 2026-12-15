import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Today's date (midnight). Providers that depend on "today" watch this so
/// they recompute when the day changes — otherwise an app left open (or in
/// the background) overnight keeps showing yesterday's food/workouts.
///
/// Changes at midnight (timer) and when the app returns to the foreground
/// ([CurrentDayController.refresh], called from the app's lifecycle hook).
final currentDayProvider = NotifierProvider<CurrentDayController, DateTime>(
  CurrentDayController.new,
);

class CurrentDayController extends Notifier<DateTime> {
  Timer? _timer;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  DateTime build() {
    ref.onDispose(() => _timer?.cancel());
    final today = _today();
    _scheduleMidnight(today);
    return today;
  }

  void _scheduleMidnight(DateTime today) {
    _timer?.cancel();
    final next = DateTime(today.year, today.month, today.day + 1);
    _timer = Timer(
      next.difference(DateTime.now()) + const Duration(seconds: 1),
      refresh,
    );
  }

  /// Re-checks the date; only notifies listeners if it actually changed.
  void refresh() {
    final today = _today();
    if (today != state) state = today;
    _scheduleMidnight(today);
  }
}
