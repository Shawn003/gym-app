import '../../../core/database/database.dart';

/// One Monday-to-Sunday week of cardio, newest day first.
class CardioWeek {
  CardioWeek(this.monday, this.days);

  /// Monday (midnight) the week starts on.
  final DateTime monday;

  /// Day (midnight) → that day's entries, newest day first.
  final Map<DateTime, List<CardioSession>> days;

  Iterable<CardioSession> get all => days.values.expand((d) => d);
  int get sessions => all.length;
  int get minutes => all.fold(0, (s, c) => s + c.minutes);
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime _monday(DateTime d) {
  final day = _day(d);
  return DateTime(day.year, day.month, day.day - (day.weekday - 1));
}

/// Groups [sessions] (any order) into weeks, newest week first, with
/// weekly totals (sessions, minutes).
List<CardioWeek> groupCardioByWeek(Iterable<CardioSession> sessions) {
  final sorted = [...sessions]..sort((a, b) => b.date.compareTo(a.date));
  final weeks = <DateTime, CardioWeek>{};
  for (final c in sorted) {
    final week = weeks.putIfAbsent(
      _monday(c.date),
      () => CardioWeek(_monday(c.date), {}),
    );
    (week.days[_day(c.date)] ??= []).add(c);
  }
  return weeks.values.toList();
}
