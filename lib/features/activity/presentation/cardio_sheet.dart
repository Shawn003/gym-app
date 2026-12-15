import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/database.dart';
import '../../../core/database/enums.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/utils/enum_label.dart';
import '../../../core/widgets/reason_text.dart';
import 'activity_providers.dart';

typedef CardioInput = ({
  DateTime day,
  CardioKind kind,
  int minutes,
  CardioIntensity intensity,
});

/// [day] at the time of day of [time] (so entries on a day keep a sane order).
DateTime cardioDateFor(DateTime day, DateTime time) =>
    DateTime(day.year, day.month, day.day, time.hour, time.minute);

/// Log new cardio (today by default, or [day]). Past days show a
/// confirmation, since they don't appear on the Today card.
Future<void> logCardio(
  BuildContext context,
  WidgetRef ref, {
  DateTime? day,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final r = await showModalBottomSheet<CardioInput>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => CardioSheet(initialDay: day),
  );
  if (r == null) return;
  final now = DateTime.now();
  final isToday = DateUtils.isSameDay(r.day, now);
  await ref
      .read(activityRepositoryProvider)
      .addCardio(
        date: isToday ? now : cardioDateFor(r.day, now),
        kind: r.kind,
        minutes: r.minutes,
        intensity: r.intensity,
      );
  if (!isToday) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Cardio logged for ${DateFormat('EEE, d MMM').format(r.day)}',
        ),
      ),
    );
  }
}

/// Edit an existing entry: same sheet, pre-filled. Keeps its time of day.
Future<void> editCardio(
  BuildContext context,
  WidgetRef ref,
  CardioSession c,
) async {
  final r = await showModalBottomSheet<CardioInput>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => CardioSheet(initial: c),
  );
  if (r == null) return;
  await ref
      .read(activityRepositoryProvider)
      .updateCardio(
        c.id,
        date: cardioDateFor(r.day, c.date),
        kind: r.kind,
        minutes: r.minutes,
        intensity: r.intensity,
      );
}

/// The log/edit cardio form. Pops a [CardioInput] on Save.
class CardioSheet extends StatefulWidget {
  const CardioSheet({super.key, this.initial, this.initialDay});

  /// Editing this entry (null = logging a new one).
  final CardioSession? initial;

  /// Day to start on when logging (default today).
  final DateTime? initialDay;

  @override
  State<CardioSheet> createState() => _CardioSheetState();
}

class _CardioSheetState extends State<CardioSheet> {
  late CardioKind _kind = widget.initial?.kind ?? CardioKind.inclineWalk;
  late CardioIntensity _intensity =
      widget.initial?.intensity ?? CardioIntensity.moderate;
  late int _minutes = widget.initial?.minutes ?? 20;
  late DateTime _day = DateUtils.dateOnly(
    widget.initial?.date ?? widget.initialDay ?? DateTime.now(),
  );

  Future<void> _pickDay() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final first = DateTime(today.year - 1, today.month, today.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _day.isBefore(first) ? first : _day,
      firstDate: _day.isBefore(first) ? _day : first,
      lastDate: today,
    );
    if (picked != null && mounted) setState(() => _day = picked);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isToday = DateUtils.isSameDay(_day, DateTime.now());
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Space.page,
        0,
        Space.page,
        Space.page + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.initial == null ? 'Log cardio' : 'Edit cardio',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: Space.s),
          OutlinedButton.icon(
            onPressed: _pickDay,
            icon: const Icon(Icons.calendar_today, size: 18),
            label: Text(
              isToday ? 'Today' : DateFormat('EEE, d MMM y').format(_day),
            ),
          ),
          const SizedBox(height: Space.m),
          Wrap(
            spacing: Space.s,
            runSpacing: Space.s,
            children: [
              for (final k in CardioKind.values)
                ChoiceChip(
                  label: Text(k.label),
                  selected: _kind == k,
                  onSelected: (_) => setState(() => _kind = k),
                ),
            ],
          ),
          const SizedBox(height: Space.l),
          Row(
            children: [
              IconButton.filledTonal(
                tooltip: '5 minutes less',
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(Tap.min),
                ),
                onPressed: _minutes > 5
                    ? () => setState(() => _minutes -= 5)
                    : null,
                icon: const Icon(Icons.remove),
              ),
              Expanded(
                child: Text(
                  '$_minutes min',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              IconButton.filledTonal(
                tooltip: '5 minutes more',
                style: IconButton.styleFrom(
                  minimumSize: const Size.square(Tap.min),
                ),
                onPressed: () => setState(() => _minutes += 5),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          const SizedBox(height: Space.l),
          SegmentedButton<CardioIntensity>(
            showSelectedIcon: false,
            segments: [
              for (final i in CardioIntensity.values)
                ButtonSegment(value: i, label: Text(i.label)),
            ],
            selected: {_intensity},
            onSelectionChanged: (s) => setState(() => _intensity = s.single),
          ),
          const SizedBox(height: Space.s),
          const ReasonText(
            'In a cut, easy-to-moderate cardio (incline walking, cycling) '
            'burns calories without hurting your lifting. Keep hard sessions '
            'away from leg days.',
          ),
          const SizedBox(height: Space.l),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(Tap.button),
            ),
            onPressed: () => Navigator.pop<CardioInput>(context, (
              day: _day,
              kind: _kind,
              minutes: _minutes,
              intensity: _intensity,
            )),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
