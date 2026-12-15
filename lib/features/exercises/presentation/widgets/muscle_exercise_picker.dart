import 'package:flutter/material.dart';

import '../../../../core/utils/enum_label.dart';
import '../../domain/exercise_filter.dart';
import '../../domain/library_entry.dart';
import '../../domain/muscle_group.dart';
import 'exercise_thumb.dart';
import '../../../../core/theme/tokens.dart';

/// Search bar + "browse by muscle" grid, shared by every screen that picks an
/// exercise to add somewhere (session, template). Typing searches the whole
/// library by name; with the search empty, tapping a muscle group shows the
/// exercises for it — this is the primary way in, since remembering an exact
/// exercise name is the thing users forget, not which muscle they want to hit.
///
/// Lists the whole library (your exercises + the bundled picture library);
/// exercises you use most come first.
class MuscleExercisePicker extends StatefulWidget {
  const MuscleExercisePicker({
    super.key,
    required this.entries,
    required this.onEntryTap,
    this.usage = const {},
  });

  final List<LibraryEntry> entries;
  final ValueChanged<LibraryEntry> onEntryTap;

  /// Exercise id → times used, to rank your regular exercises first.
  final Map<int, int> usage;

  @override
  State<MuscleExercisePicker> createState() => _MuscleExercisePickerState();
}

class _MuscleExercisePickerState extends State<MuscleExercisePicker> {
  String _query = '';
  MuscleGroup? _group;

  static const Map<MuscleGroup, IconData> _groupIcons = {
    MuscleGroup.chest: Icons.fitness_center,
    MuscleGroup.back: Icons.rowing,
    MuscleGroup.shoulders: Icons.accessibility_new,
    MuscleGroup.arms: Icons.sports_gymnastics,
    MuscleGroup.legs: Icons.directions_run,
    MuscleGroup.glutes: Icons.self_improvement,
    MuscleGroup.core: Icons.crop_square,
    MuscleGroup.fullBody: Icons.all_inclusive,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showingGrid = _query.isEmpty && _group == null;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.l, Space.s, Space.l, Space.s),
          child: SearchBar(
            hintText: 'Search exercises',
            leading: const Icon(Icons.search),
            onChanged: (v) => setState(() => _query = v),
            trailing: [
              if (_query.isNotEmpty)
                IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _query = ''),
                ),
            ],
          ),
        ),
        if (_group != null && _query.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.s),
            child: Align(
              alignment: Alignment.centerLeft,
              child: InputChip(
                avatar: Icon(_groupIcons[_group], size: 18),
                label: Text(_group!.label),
                onDeleted: () => setState(() => _group = null),
              ),
            ),
          ),
        const Divider(height: 1),
        Expanded(child: showingGrid ? _buildGrid() : _buildList(theme)),
      ],
    );
  }

  Widget _buildGrid() {
    return GridView.count(
      padding: const EdgeInsets.all(Space.l),
      crossAxisCount: 2,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.8,
      children: [
        for (final group in MuscleGroup.values)
          _MuscleGroupCard(
            group: group,
            icon: _groupIcons[group]!,
            onTap: () => setState(() => _group = group),
          ),
      ],
    );
  }

  Widget _buildList(ThemeData theme) {
    final filter = _query.isNotEmpty
        ? ExerciseFilter(query: _query)
        : ExerciseFilter(muscles: musclesInGroup(_group!));
    int used(LibraryEntry e) =>
        e.isSaved ? (widget.usage[e.exercise!.id] ?? 0) : 0;
    final filtered = applyEntryFilter(widget.entries, filter)
      ..sort((a, b) {
        final byUse = used(b).compareTo(used(a));
        if (byUse != 0) return byUse;
        if (a.isSaved != b.isSaved) return a.isSaved ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Space.xxl),
          child: Text(
            'No matches.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.outline,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: filtered.length,
      itemBuilder: (context, i) {
        final ex = filtered[i];
        final timesUsed = used(ex);
        return ListTile(
          key: ValueKey(ex.key),
          minTileHeight: 72,
          leading: ExerciseThumb(asset: ex.thumbnail, size: 52),
          title: Text(ex.name),
          subtitle: Text(
            '${timesUsed > 0 ? 'Done $timesUsed× · ' : ''}'
            '${ex.equipment.label} · '
            '${ex.primaryMuscles.map((m) => m.label).join(', ')}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.add_circle_outline),
          onTap: () => widget.onEntryTap(ex),
        );
      },
    );
  }
}

class _MuscleGroupCard extends StatelessWidget {
  const _MuscleGroupCard({
    required this.group,
    required this.icon,
    required this.onTap,
  });

  final MuscleGroup group;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.surfaceContainerHighest,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Space.l),
          child: Row(
            children: [
              Icon(icon, color: theme.colorScheme.primary),
              const SizedBox(width: Space.m),
              Expanded(
                child: Text(group.label, style: theme.textTheme.titleMedium),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
