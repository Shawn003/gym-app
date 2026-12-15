import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// A compact month grid (Monday-first) that dots days with a marker and
/// highlights the selected day. Pure presentation — parent owns the state.
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    required this.markedDays,
    this.activityDays = const {},
    required this.selected,
    required this.onSelect,
    required this.onPrevMonth,
    required this.onNextMonth,
  });

  /// Any day within the month to display.
  final DateTime month;

  /// Date-only (midnight) days that should show a marker dot.
  final Set<DateTime> markedDays;

  /// Days with cardio or steps logged: a second, differently coloured dot.
  final Set<DateTime> activityDays;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = DateTime(month.year, month.month, 1);
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    final leading = first.weekday - 1; // Monday = 1 → 0 blanks

    final cells = <int?>[
      ...List.filled(leading, null),
      ...List.generate(daysInMonth, (i) => i + 1),
    ];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    return Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: onPrevMonth,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                DateFormat.yMMMM().format(month),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed: onNextMonth,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
              Expanded(
                child: Center(
                  child: Text(
                    d,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.outline,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        for (var w = 0; w < cells.length ~/ 7; w++)
          Row(
            children: [
              for (var d = 0; d < 7; d++)
                _DayCell(
                  day: cells[w * 7 + d],
                  month: month,
                  markedDays: markedDays,
                  activityDays: activityDays,
                  selected: selected,
                  onSelect: onSelect,
                ),
            ],
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.month,
    required this.markedDays,
    required this.activityDays,
    required this.selected,
    required this.onSelect,
  });

  final int? day;
  final DateTime month;
  final Set<DateTime> markedDays;
  final Set<DateTime> activityDays;
  final DateTime? selected;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    if (day == null) return const Expanded(child: SizedBox(height: 44));
    final theme = Theme.of(context);
    final date = DateTime(month.year, month.month, day!);
    final marked = markedDays.contains(date);
    final active = activityDays.contains(date);
    final isSelected = selected != null && DateUtils.isSameDay(selected!, date);
    final isToday = DateUtils.isSameDay(date, DateTime.now());

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => onSelect(date),
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: isSelected ? theme.colorScheme.primary : null,
              borderRadius: BorderRadius.circular(10),
              border: isToday && !isSelected
                  ? Border.all(color: theme.colorScheme.outlineVariant)
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$day',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: isSelected
                        ? theme.colorScheme.onPrimary
                        : theme.colorScheme.onSurface,
                    fontWeight: isToday ? FontWeight.bold : null,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Workout dot, then cardio/steps dot.
                    _Dot(
                      color: marked
                          ? (isSelected
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.primary)
                          : null,
                    ),
                    if (active) ...[
                      const SizedBox(width: 2),
                      _Dot(
                        color: isSelected
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.tertiary,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  /// Null = an invisible placeholder (keeps the layout steady).
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
    width: 6,
    height: 6,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color ?? Colors.transparent,
    ),
  );
}
