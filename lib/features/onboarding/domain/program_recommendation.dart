import '../../../core/database/enums.dart';
import '../../training/domain/program_library.dart';
import '../../training/domain/program_templates.dart';

/// The first-run question "What's your main goal?".
enum FirstGoal { loseFat, buildMuscle, getStronger }

extension FirstGoalProfile on FirstGoal {
  /// Stored on the profile (existing column).
  Goal get goal => switch (this) {
    FirstGoal.loseFat => Goal.fatLoss,
    FirstGoal.buildMuscle => Goal.hypertrophy,
    FirstGoal.getStronger => Goal.strength,
  };

  /// Drives progression (a cut protects strength instead of chasing PRs).
  TrainingPhase get phase => switch (this) {
    FirstGoal.loseFat => TrainingPhase.fatLoss,
    FirstGoal.buildMuscle => TrainingPhase.gain,
    FirstGoal.getStronger => TrainingPhase.maintain,
  };
}

/// A program offered on the welcome screen, with why it fits.
class PlanChoice {
  const PlanChoice(this.plan, this.why);
  final ProgramTemplate plan;
  final String why;
}

class Recommendation {
  const Recommendation(this.best, this.alternatives);
  final PlanChoice best;

  /// Exactly two other good fits.
  final List<PlanChoice> alternatives;
}

const _blurbs = <String, String>{
  'library_fierce5':
      'Made for beginners: short full-body sessions alternating A and B.',
  'full_body_3':
      'The least time in the gym: your whole body each session, easy to '
      'recover from.',
  'upper_lower_4':
      'Every muscle twice a week with short leg days — built for cutting.',
  'ppl':
      'Push, pull and legs in a rotation that fits however many days you '
      'train.',
  'library_phul': 'Two heavy power days and two pump days: strength and size.',
  'library_ul_hypertrophy':
      'Upper/lower with more volume, aimed at muscle growth.',
  'library_lyle_gbr': 'A classic upper/lower routine for steady size gains.',
  'library_phat':
      'Power days plus hypertrophy days, for experienced lifters chasing '
      'strength and size.',
  'library_bro_split': 'One muscle group a day, lots of volume per muscle.',
  'library_reddit_ppl':
      'The popular 6-day push/pull/legs with steady progression on the big '
      'lifts.',
  'library_arnold':
      'Chest & back / shoulders & arms / legs, twice a week — high volume.',
};

/// Picks a program (plus two alternatives) for a brand-new user. Pure and
/// deterministic. [days] is clamped to 2–6; advanced counts as intermediate.
Recommendation recommendProgram({
  required FirstGoal goal,
  required int days,
  required Experience experience,
}) {
  final d = days.clamp(2, 6);
  final beginner = experience == Experience.beginner;
  final fierce = libraryAsTemplate(fierce5);
  final phulT = libraryAsTemplate(phul);
  final ulHyp = libraryAsTemplate(upperLowerHypertrophy);
  final lyle = libraryAsTemplate(lyleGbr);
  final phatT = libraryAsTemplate(phat);
  final bro = libraryAsTemplate(broSplit);
  final reddit = libraryAsTemplate(redditPpl);
  final arnold = libraryAsTemplate(arnoldSplit);

  final List<ProgramTemplate> ranked;
  if (d <= 3) {
    ranked = beginner && goal != FirstGoal.loseFat
        ? [fierce, fullBody, upperLower]
        : [fullBody, fierce, upperLower];
  } else if (d == 4) {
    ranked = goal == FirstGoal.loseFat
        ? [upperLower, fullBody, beginner ? pushPullLegs : phulT]
        : beginner
        ? [upperLower, fierce, pushPullLegs]
        : goal == FirstGoal.buildMuscle
        ? [ulHyp, lyle, upperLower]
        : [phulT, upperLower, ulHyp];
  } else if (d == 5) {
    ranked = goal == FirstGoal.loseFat
        ? [pushPullLegs, upperLower, beginner ? fullBody : phatT]
        : beginner
        ? [pushPullLegs, upperLower, reddit]
        : goal == FirstGoal.buildMuscle
        ? [bro, phatT, pushPullLegs]
        : [phatT, phulT, pushPullLegs];
  } else {
    ranked = goal == FirstGoal.loseFat
        ? [pushPullLegs, reddit, upperLower]
        : beginner
        ? [reddit, pushPullLegs, upperLower]
        : goal == FirstGoal.buildMuscle
        ? [reddit, arnold, pushPullLegs]
        : [reddit, phatT, pushPullLegs];
  }

  PlanChoice choice(ProgramTemplate p) {
    final fit = p.sessionsPerWeek == d
        ? 'Matches your $d days a week.'
        : 'Planned for ${p.sessionsPerWeek} days a week; the rotation just '
              'continues on the days you train.';
    return PlanChoice(p, '$fit ${_blurbs[p.id] ?? p.summary}');
  }

  return Recommendation(choice(ranked[0]), [
    choice(ranked[1]),
    choice(ranked[2]),
  ]);
}
