import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/sessions/presentation/widgets/active_workout_bar.dart';

/// Bottom-tab scaffold: Today | Train | Progress | Profile. Each tab keeps
/// its own navigation stack (go_router StatefulShellRoute).
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _tabs = [
    (icon: Icons.today_outlined, selected: Icons.today, label: 'Today'),
    (
      icon: Icons.fitness_center_outlined,
      selected: Icons.fitness_center,
      label: 'Train',
    ),
    (
      icon: Icons.insights_outlined,
      selected: Icons.insights,
      label: 'Progress',
    ),
    (icon: Icons.person_outline, selected: Icons.person, label: 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ActiveWorkoutBar(),
          NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: (i) => navigationShell.goBranch(
              i,
              // Tapping the current tab again pops it back to its root.
              initialLocation: i == navigationShell.currentIndex,
            ),
            destinations: [
              for (final t in _tabs)
                NavigationDestination(
                  icon: Icon(t.icon),
                  selectedIcon: Icon(t.selected),
                  label: t.label,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
