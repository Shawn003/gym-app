import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Thin wrapper around local notifications for the rest timer.
///
/// Local notifications are a mobile/desktop feature — on the web preview every
/// method is a safe no-op, so nothing here breaks a Chrome build. The in-app
/// countdown works everywhere regardless.
class RestNotifications {
  RestNotifications._();
  static final RestNotifications instance = RestNotifications._();

  static const int _restDoneId = 1001;
  static const String _channelId = 'rest_timer';
  static const String _channelName = 'Rest timer';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    if (kIsWeb) return;
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      );
      // No permission prompt here: a brand-new user shouldn't be asked
      // before they've seen the app. See [ensurePermission].
      await _plugin.initialize(settings: settings);
      _ready = true;
    } catch (_) {
      // Platform without support (e.g. web/tests) — stay a no-op.
      _ready = false;
    }
  }

  bool _asked = false;

  /// Asks for notification permission (Android 13+) — called the first time
  /// a rest timer starts, when "Rest over" alerts obviously make sense.
  /// Once per app run; if already granted, Android shows nothing.
  Future<void> ensurePermission() async {
    if (kIsWeb || !_ready || _asked) return;
    _asked = true;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (_) {
      // Ignore — the in-app countdown works without notifications.
    }
  }

  /// Fires immediately; call when the rest countdown reaches zero.
  Future<void> notifyRestOver() async {
    if (kIsWeb || !_ready) return;
    try {
      await _plugin.show(
        id: _restDoneId,
        title: 'Rest over',
        body: 'Time for your next set 💪',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: 'Alerts when your rest timer finishes',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    } catch (_) {
      // Ignore — the in-app timer already surfaced the state.
    }
  }

  Future<void> cancelRest() async {
    if (kIsWeb || !_ready) return;
    try {
      await _plugin.cancel(id: _restDoneId);
    } catch (_) {}
  }
}
