import 'package:block_stage/block_stage.dart';
import 'package:test/test.dart';

void main() {
  test('runs at 20 ticks a second, slower when told so', () {
    final StageClock clock = StageClock()..advance(0.1);
    expect(clock.ticks, closeTo(2, 1e-9));
    clock
      ..rate = 0.25
      ..advance(0.2);
    expect(clock.ticks, closeTo(3, 1e-9));
  });

  test('stands still when stopped and goes where it is told', () {
    final StageClock clock = StageClock(plays: false)..advance(0.1);
    expect(clock.ticks, 0);
    clock.seek(55);
    expect(clock.ticks, 55);
  });

  test('starts over or stops at its end', () {
    final StageClock round = StageClock(ticks: 19, end: 20)..advance(0.1);
    expect(round.ticks, closeTo(1, 1e-9));
    final StageClock once = StageClock(ticks: 19, end: 20, loops: false)
      ..advance(0.1);
    expect(once.ticks, 20);
    expect(once.plays, isFalse);
  });
}
