import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/tokens.dart';
import '../../../../core/widgets/reason_text.dart';
import '../../../../core/widgets/section_card.dart';
import '../../../../core/widgets/stat_tile.dart';
import '../../../body/domain/weight_trend.dart';
import '../../../body/presentation/body_providers.dart';
import '../../../nutrition/domain/serving.dart';

/// Morning check-in: one tap to log today's weight (pre-filled with your last
/// one), then the 7-day average and weekly rate — the numbers that matter.
class CheckInCard extends ConsumerStatefulWidget {
  const CheckInCard({super.key});

  @override
  ConsumerState<CheckInCard> createState() => _CheckInCardState();
}

class _CheckInCardState extends ConsumerState<CheckInCard> {
  final _controller = TextEditingController();
  bool _editing = false;
  bool _prefilled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trend = ref.watch(weightTrendProvider);
    final last = trend.days.isEmpty ? null : trend.days.last.weight;
    if (!_prefilled && last != null) {
      _controller.text = _fmt(last);
      _prefilled = true;
    }
    final logged = trend.today != null && !_editing;

    return SectionCard(
      icon: Icons.monitor_weight_outlined,
      title: logged ? 'Weighed in ✓' : 'Morning weigh-in',
      trailing: logged
          ? IconButton(
              tooltip: 'Change today\'s weight',
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: () => setState(() {
                _editing = true;
                _controller.text = _fmt(trend.today!);
              }),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!logged)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    style: theme.textTheme.titleLarge,
                    decoration: const InputDecoration(
                      suffixText: 'kg',
                      hintText: 'e.g. 97.4',
                    ),
                    onSubmitted: (_) => _save(),
                  ),
                ),
                const SizedBox(width: Space.m),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(96, Tap.button),
                  ),
                  onPressed: _save,
                  child: const Text('Save'),
                ),
              ],
            ),
          if (!logged) const SizedBox(height: Space.m),
          _TrendRow(trend: trend),
          const SizedBox(height: Space.s),
          ReasonText(trend.reason),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final w = parseLocaleNumber(_controller.text);
    if (w == null || w < 25 || w > 350) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Enter your weight in kg')));
      return;
    }
    await ref.read(bodyRepositoryProvider).saveWeightForDay(DateTime.now(), w);
    if (mounted) setState(() => _editing = false);
  }
}

String _fmt(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

class _TrendRow extends StatelessWidget {
  const _TrendRow({required this.trend});
  final WeightTrend trend;

  @override
  Widget build(BuildContext context) {
    final status = StatusColors.of(context);
    final rate = trend.weeklyChangeKg;
    final pct = trend.weeklyChangePct;
    Color? rateColor;
    String? rateCaption;
    if (pct != null) {
      if (pct < -1.0) {
        rateColor = status.bad;
        rateCaption = 'faster than 1%/wk — risks muscle';
      } else if (pct <= -0.4) {
        rateColor = status.good;
        rateCaption = '${pct.toStringAsFixed(1)}%/wk — on target';
      } else if (pct < 0) {
        rateColor = status.warn;
        rateCaption = '${pct.toStringAsFixed(1)}%/wk — slower than 0.5%';
      } else {
        rateColor = status.warn;
        rateCaption = '+${pct.toStringAsFixed(1)}%/wk — not losing';
      }
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: StatTile(
            label: 'Today',
            value: trend.today == null ? '—' : _fmt(trend.today!),
            unit: trend.today == null ? null : 'kg',
          ),
        ),
        Expanded(
          child: StatTile(
            label: '7-day avg',
            value: trend.average7 == null
                ? '—'
                : trend.average7!.toStringAsFixed(1),
            unit: trend.average7 == null ? null : 'kg',
          ),
        ),
        Expanded(
          child: StatTile(
            label: 'Per week',
            value: rate == null
                ? '—'
                : '${rate > 0 ? '+' : ''}${rate.toStringAsFixed(2)}',
            unit: rate == null ? null : 'kg',
            valueColor: rateColor,
            caption: rateCaption ?? 'needs ~1 week',
          ),
        ),
      ],
    );
  }
}
