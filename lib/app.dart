import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/database/enums.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/current_day.dart';
import 'features/body/presentation/body_providers.dart';
import 'features/exercises/presentation/exercise_providers.dart';
import 'features/nutrition/presentation/nutrition_providers.dart';
import 'features/sessions/presentation/session_providers.dart';

class GymTrackerApp extends ConsumerStatefulWidget {
  const GymTrackerApp({super.key});

  @override
  ConsumerState<GymTrackerApp> createState() => _GymTrackerAppState();
}

class _GymTrackerAppState extends ConsumerState<GymTrackerApp> {
  // Back from the background (e.g. opened the next morning): re-check the
  // date so "today" screens don't keep showing yesterday.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(currentDayProvider.notifier).refresh(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Background job: link built-in exercises to the picture library on first
    // launch after an update (or after restoring an older backup).
    ref.watch(autoLinkProvider);
    // Background job: add the bundled Indian food library (insert-only).
    ref.watch(foodLibraryImportProvider);
    // Background job: finish workouts left unfinished >24 h ago (update-only).
    ref.watch(abandonedSessionsCleanupProvider);

    final mode = ref.watch(profileProvider).valueOrNull?.themeMode;

    return MaterialApp.router(
      title: 'Gym Tracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      // Dark by default (gym lighting); changeable in Profile → Appearance.
      themeMode: switch (mode) {
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.dark || null => ThemeMode.dark,
      },
      routerConfig: appRouter,
    );
  }
}
