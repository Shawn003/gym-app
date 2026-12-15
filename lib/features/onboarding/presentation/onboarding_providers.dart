import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../data/onboarding_repository.dart';

final onboardingRepositoryProvider = Provider<OnboardingRepository>((ref) {
  return OnboardingRepository(ref.watch(appDatabaseProvider));
});

/// True only for a brand-new user (no workouts, routines or profile).
final isNewUserProvider = StreamProvider<bool>((ref) {
  return ref.watch(onboardingRepositoryProvider).watchIsNewUser();
});
