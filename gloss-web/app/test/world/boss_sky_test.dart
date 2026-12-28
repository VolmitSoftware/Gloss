/// How a boss bar darkens the sky, tick for tick as the client does.
library;

import 'package:gloss_editor/logic/world/boss_sky.dart';
import 'package:test/test.dart';

void main() {
  test('should be dark after 20 ticks and light after 80 more', () {
    final BossSky sky = BossSky()..follow(true, 100);
    for (final (double tick, double dark) in const <(double, double)>[
      (99, 0),
      (100, 0),
      (105, .25),
      (110, .5),
      (120, 1),
      (500, 1),
    ]) {
      expect(sky.darkAt(tick), closeTo(dark, 1e-9), reason: 'at $tick');
      expect(sky.movesAt(tick), tick < 120, reason: 'at $tick');
    }
    sky.follow(false, 500);
    expect(sky.darkAt(520), closeTo(.75, 1e-9));
    expect(sky.movesAt(579), isTrue);
    expect(sky.darkAt(580), 0);
    expect(sky.movesAt(580), isFalse);
  });

  test('should turn back from where it is', () {
    final BossSky sky = BossSky()
      ..follow(true, 0)
      // The same answer again changes nothing.
      ..follow(true, 5)
      ..follow(false, 10);
    expect(sky.darkAt(10), closeTo(.5, 1e-9));
    sky.follow(true, 26);
    expect(sky.darkAt(26), closeTo(.3, 1e-9));
    expect(sky.darkAt(40), 1);
  });

  test('should have no way while time stands, and none after a new start', () {
    final BossSky sky = BossSky()..follow(true, 50, moves: false);
    expect(sky.darkAt(50), 1);
    sky.clear();
    expect(sky.darkAt(50), 0);
    expect(sky.movesAt(50), isFalse);
  });
}
