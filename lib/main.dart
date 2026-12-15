import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/notifications/rest_notifications.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Safe no-op on web; sets up the rest-timer channel on mobile.
  await RestNotifications.instance.init();
  runApp(const ProviderScope(child: GymTrackerApp()));
}
