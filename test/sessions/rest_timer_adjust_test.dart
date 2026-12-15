import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_tracker/features/sessions/presentation/rest_timer.dart';

void main() {
  late ProviderContainer c;
  setUp(() => c = ProviderContainer());
  tearDown(() => c.dispose()); // cancels the countdown timer

  RestTimerController timer() => c.read(restTimerProvider.notifier);

  test('+15 / −15 change the remaining rest', () {
    timer().start(90);
    timer().extend(15);
    expect(c.read(restTimerProvider)!.remaining, 105);
    timer().extend(-15);
    timer().extend(-15);
    expect(c.read(restTimerProvider)!.remaining, 75);
  });

  test('−15 never goes below 1 s, and progress stays within 0–1', () {
    timer().start(20);
    timer().extend(-15);
    timer().extend(-15);
    final s = c.read(restTimerProvider)!;
    expect(s.remaining, 1);
    expect(s.progress, inInclusiveRange(0, 1));
  });

  test('no timer running → adjusting does nothing', () {
    timer().extend(-15);
    expect(c.read(restTimerProvider), isNull);
  });
}
