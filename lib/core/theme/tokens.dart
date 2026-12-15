/// Design tokens — the single source for spacing, radii, sizes and motion.
/// Screens use these instead of magic numbers so the whole app stays
/// consistent.
library;

/// Spacing scale (4-pt grid).
abstract final class Space {
  static const double xxs = 2;
  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Side padding for every screen.
  static const double page = 16;

  /// Space between cards/sections on a screen.
  static const double section = 16;
}

abstract final class Radii {
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
}

/// Tap-target sizes. Mid-workout controls are bigger: sweaty hands, phone
/// on a bench.
abstract final class Tap {
  /// Minimum for any tappable control (Material says 48; we go roomier).
  static const double min = 52;

  /// Primary buttons.
  static const double button = 56;

  /// Set-logging controls in an active workout.
  static const double workout = 64;
}

abstract final class Motion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration medium = Duration(milliseconds: 250);
}
