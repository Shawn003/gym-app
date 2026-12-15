import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../features/activity/presentation/cardio_history_screen.dart';
import '../../features/backup/presentation/backup_screen.dart';
import '../../features/body/presentation/log_metrics_screen.dart';
import '../../features/body/presentation/profile_screen.dart';
import '../../features/exercises/presentation/add_exercise_screen.dart';
import '../../features/exercises/presentation/exercise_detail_screen.dart';
import '../../features/exercises/presentation/exercise_library_screen.dart';
import '../../features/exercises/presentation/exercise_link_review_screen.dart';
import '../../features/history/presentation/session_detail_screen.dart';
import '../../features/nutrition/presentation/add_custom_food_screen.dart';
import '../../features/nutrition/presentation/diary_screen.dart';
import '../../features/nutrition/presentation/food_picker_screen.dart';
import '../../features/nutrition/presentation/nutrition_settings_screen.dart';
import '../../features/profile/presentation/credits_screen.dart';
import '../../features/profile/presentation/profile_hub_screen.dart';
import '../../features/progress/presentation/progress_screen.dart';
import '../../features/sessions/presentation/active_session_screen.dart';
import '../../features/sessions/presentation/session_exercise_picker_screen.dart';
import '../../features/sessions/presentation/start_workout_screen.dart';
import '../../features/stats/presentation/prs_screen.dart';
import '../../features/templates/presentation/exercise_picker_screen.dart';
import '../../features/templates/presentation/template_editor_screen.dart';
import '../../features/templates/presentation/templates_list_screen.dart';
import '../../features/today/presentation/today_screen.dart';
import '../../features/train/presentation/train_screen.dart';
import '../../features/training/presentation/library_program_screen.dart';
import '../../features/training/presentation/program_library_screen.dart';
import '../../features/training/presentation/programs_screen.dart';
import '../../features/training/presentation/routine_draft_screen.dart';
import '../../features/training/presentation/training_settings_screen.dart';
import 'app_shell.dart';

final _rootKey = GlobalKey<NavigatorState>();

/// App navigation.
///
/// The four tab roots live in a [StatefulShellRoute] (bottom bar, each tab
/// keeps its own state). Every other screen is a full-screen route pushed on
/// the ROOT navigator, so opening e.g. "log weight" from Today never jumps
/// you to another tab, and the active workout gets the whole screen.
final appRouter = GoRouter(
  navigatorKey: _rootKey,
  initialLocation: '/today',
  routes: [
    GoRoute(path: '/', redirect: (_, _) => '/today'),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AppShell(navigationShell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/today',
              name: 'today',
              builder: (context, state) => const TodayScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/train',
              name: 'train',
              builder: (context, state) => const TrainScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/progress',
              name: 'progress',
              builder: (context, state) => const ProgressScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              name: 'profile',
              builder: (context, state) => const ProfileHubScreen(),
            ),
          ],
        ),
      ],
    ),

    // ── Full-screen routes ─────────────────────────────────────────────────
    GoRoute(
      path: '/exercises',
      name: 'exercises',
      parentNavigatorKey: _rootKey,
      builder: (context, state) => const ExerciseLibraryScreen(),
      routes: [
        GoRoute(
          path: 'add',
          name: 'add-exercise',
          builder: (context, state) => const AddExerciseScreen(),
        ),
        GoRoute(
          path: 'review',
          name: 'exercise-link-review',
          builder: (context, state) => const ExerciseLinkReviewScreen(),
        ),
        GoRoute(
          path: 'db/:datasetId',
          name: 'dataset-exercise-detail',
          builder: (context, state) => ExerciseDetailScreen.dataset(
            datasetId: state.pathParameters['datasetId']!,
          ),
        ),
        GoRoute(
          path: ':id',
          name: 'exercise-detail',
          builder: (context, state) => ExerciseDetailScreen(
            exerciseId: int.parse(state.pathParameters['id']!),
          ),
        ),
      ],
    ),
    GoRoute(
      path: '/start',
      name: 'start-workout',
      parentNavigatorKey: _rootKey,
      builder: (context, state) => const StartWorkoutScreen(),
    ),
    GoRoute(
      path: '/session/:id',
      name: 'active-session',
      parentNavigatorKey: _rootKey,
      builder: (context, state) => ActiveSessionScreen(
        sessionId: int.parse(state.pathParameters['id']!),
      ),
      routes: [
        GoRoute(
          path: 'add',
          name: 'session-add-exercise',
          builder: (context, state) => SessionExercisePickerScreen(
            sessionId: int.parse(state.pathParameters['id']!),
          ),
        ),
      ],
    ),
    GoRoute(
      path: '/history/session/:id',
      name: 'history-session',
      parentNavigatorKey: _rootKey,
      builder: (context, state) => SessionDetailScreen(
        sessionId: int.parse(state.pathParameters['id']!),
      ),
    ),
    GoRoute(
      path: '/prs',
      name: 'prs',
      parentNavigatorKey: _rootKey,
      builder: (context, state) => const PrsScreen(),
    ),
    GoRoute(
      path: '/templates',
      name: 'templates',
      parentNavigatorKey: _rootKey,
      builder: (context, state) => const TemplatesListScreen(),
      routes: [
        GoRoute(
          path: 'programs',
          name: 'programs',
          builder: (context, state) => const ProgramsScreen(),
        ),
        GoRoute(
          path: 'draft',
          name: 'routine-draft',
          builder: (context, state) => const RoutineDraftScreen(),
        ),
        GoRoute(
          path: ':id',
          name: 'template-editor',
          builder: (context, state) => TemplateEditorScreen(
            templateId: int.parse(state.pathParameters['id']!),
          ),
          routes: [
            GoRoute(
              path: 'add',
              name: 'template-add-exercise',
              builder: (context, state) => ExercisePickerScreen(
                templateId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/nutrition',
      name: 'nutrition',
      parentNavigatorKey: _rootKey,
      builder: (context, state) => const DiaryScreen(),
      routes: [
        GoRoute(
          path: 'food/:id',
          name: 'food-edit',
          builder: (context, state) => AddCustomFoodScreen(
            foodId: int.parse(state.pathParameters['id']!),
          ),
        ),
        GoRoute(
          path: 'add',
          name: 'nutrition-add',
          builder: (context, state) => const FoodPickerScreen(),
          routes: [
            GoRoute(
              path: 'new',
              name: 'nutrition-add-new',
              builder: (context, state) => const AddCustomFoodScreen(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: '/body',
      name: 'body',
      parentNavigatorKey: _rootKey,
      builder: (context, state) => const ProfileScreen(),
      routes: [
        GoRoute(
          path: 'log',
          name: 'body-log',
          builder: (context, state) => const LogMetricsScreen(),
        ),
      ],
    ),
    GoRoute(
      path: '/settings/training',
      name: 'training-settings',
      parentNavigatorKey: _rootKey,
      builder: (context, state) => const TrainingSettingsScreen(),
    ),
    GoRoute(
      path: '/settings/nutrition',
      name: 'nutrition-settings',
      parentNavigatorKey: _rootKey,
      builder: (context, state) => const NutritionSettingsScreen(),
    ),
    GoRoute(
      path: '/library',
      name: 'program-library',
      parentNavigatorKey: _rootKey,
      builder: (context, state) => const ProgramLibraryScreen(),
      routes: [
        GoRoute(
          path: ':programId',
          name: 'library-program',
          builder: (context, state) => LibraryProgramScreen(
            programId: state.pathParameters['programId']!,
          ),
        ),
      ],
    ),
    GoRoute(
      path: '/about',
      name: 'about',
      parentNavigatorKey: _rootKey,
      builder: (context, state) => const CreditsScreen(),
    ),
    GoRoute(
      path: '/backup',
      name: 'backup',
      parentNavigatorKey: _rootKey,
      builder: (context, state) => const BackupScreen(),
    ),
    GoRoute(
      path: '/cardio',
      name: 'cardio-history',
      parentNavigatorKey: _rootKey,
      builder: (context, state) => const CardioHistoryScreen(),
    ),
  ],
);
