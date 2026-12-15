import '../../../core/database/enums.dart';
import '../../../core/utils/enum_label.dart';

/// Broad, gym-goer-friendly muscle groupings for browsing exercises by body
/// part (e.g. when adding to a workout). The fine-grained [Muscle] enum is
/// still what's stored on each exercise and used for balance analytics.
enum MuscleGroup { chest, back, shoulders, arms, legs, glutes, core, fullBody }

extension MuscleGroupLabel on MuscleGroup {
  String get label => humanizeEnum(name);
}

/// The [Muscle] values that fall under each [MuscleGroup]. Every [Muscle]
/// value appears in exactly one group (see the domain test for this file).
const Map<MuscleGroup, Set<Muscle>> muscleGroupMembers = {
  MuscleGroup.chest: {Muscle.chest, Muscle.serratus},
  MuscleGroup.back: {
    Muscle.upperBack,
    Muscle.lats,
    Muscle.traps,
    Muscle.lowerBack,
  },
  MuscleGroup.shoulders: {
    Muscle.frontDelts,
    Muscle.sideDelts,
    Muscle.rearDelts,
  },
  MuscleGroup.arms: {Muscle.biceps, Muscle.triceps, Muscle.forearms},
  MuscleGroup.legs: {
    Muscle.quads,
    Muscle.hamstrings,
    Muscle.calves,
    Muscle.adductors,
    Muscle.abductors,
    Muscle.hipFlexors,
  },
  MuscleGroup.glutes: {Muscle.glutes},
  MuscleGroup.core: {Muscle.abs, Muscle.obliques, Muscle.neck},
  MuscleGroup.fullBody: {Muscle.fullBody},
};

/// The [Muscle] values to filter by when browsing [group] — matches if an
/// exercise's primary OR secondary muscle is a member (same semantics as the
/// existing muscle filter).
Set<Muscle> musclesInGroup(MuscleGroup group) =>
    muscleGroupMembers[group] ?? const {};

/// The [MuscleGroup] a [Muscle] belongs to (each muscle is in exactly one).
MuscleGroup groupOf(Muscle muscle) =>
    muscleGroupMembers.entries.firstWhere((e) => e.value.contains(muscle)).key;
