/// Pure date helpers used by history, streaks and analytics.
extension DateX on DateTime {
  /// Midnight of this date, dropping the time component.
  DateTime get startOfDay => DateTime(year, month, day);

  /// True if [other] falls on the same calendar day (local time).
  bool isSameDay(DateTime other) =>
      year == other.year && month == other.month && day == other.day;
}

/// Whole calendar days from [a] to [b] (ignores time-of-day). Can be negative.
int daysBetween(DateTime a, DateTime b) =>
    b.startOfDay.difference(a.startOfDay).inDays;

/// Whole years between [birthDate] and [now] (defaults to today) — accounts
/// for whether this year's birthday has happened yet.
int ageInYears(DateTime birthDate, {DateTime? now}) {
  final today = now ?? DateTime.now();
  var age = today.year - birthDate.year;
  final hadBirthdayThisYear =
      (today.month > birthDate.month) ||
      (today.month == birthDate.month && today.day >= birthDate.day);
  if (!hadBirthdayThisYear) age--;
  return age;
}
