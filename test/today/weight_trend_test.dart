import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/core/insights/confidence.dart';
import 'package:gym_tracker/features/body/domain/weight_trend.dart';

void main() {
  final now = DateTime(2026, 10, 2, 8);
  ({DateTime date, double weight}) w(int daysAgo, double kg, {int hour = 7}) =>
      (date: DateTime(2026, 10, 2 - daysAgo, hour), weight: kg);

  test('losing ~0.5 kg/week steadily → rate ≈ −0.5, ~−0.5%/wk', () {
    final entries = [
      for (var d = 20; d >= 0; d--) w(d, 98 - (20 - d) * 0.5 / 7),
    ];
    final t = computeWeightTrend(entries, now);
    expect(t.weeklyChangeKg, closeTo(-0.5, 0.01));
    expect(t.weeklyChangePct, closeTo(-0.52, 0.02));
    expect(t.today, closeTo(96.57, 0.01));
    expect(t.sufficiency.level, Confidence.high);
  });

  test('daily noise does not hide the trend (regression, not two days)', () {
    final noise = [0.8, -0.6, 0.3, -0.9, 0.5, -0.2, 0.7];
    final entries = [
      for (var d = 20; d >= 0; d--)
        w(d, 98 - (20 - d) * 0.1 + noise[d % noise.length]),
    ];
    final t = computeWeightTrend(entries, now);
    expect(t.weeklyChangeKg, closeTo(-0.7, 0.25));
  });

  test('7-day average uses the last 7 days only', () {
    final t = computeWeightTrend([
      w(10, 120),
      w(2, 98),
      w(1, 97),
      w(0, 96),
    ], now);
    expect(t.average7, 97);
  });

  test('two weigh-ins in one day: the later one counts', () {
    final t = computeWeightTrend([w(0, 99, hour: 6), w(0, 97, hour: 7)], now);
    expect(t.today, 97);
    expect(t.days.length, 1);
  });

  test('too little data → no rate, honest note', () {
    final t = computeWeightTrend([w(1, 98), w(0, 97.8)], now);
    expect(t.weeklyChangeKg, isNull);
    expect(t.reason, contains('Low confidence'));
  });

  test('no data → tells you how to weigh in', () {
    final t = computeWeightTrend(const [], now);
    expect(t.average7, isNull);
    expect(t.reason, contains('Weigh in each morning'));
  });

  test('rolling 7-day average for charts', () {
    final days = dailyWeights([w(2, 100), w(1, 98), w(0, 96)]);
    expect(rollingAverage(days).map((d) => d.weight), [100, 99, 98]);
  });
}
