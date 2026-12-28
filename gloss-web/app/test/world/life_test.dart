/// What presses do to the creature on a stage.
library;

import 'package:gloss_editor/stage/world_life.dart';
import 'package:test/test.dart';

void main() {
  test('a hit takes three, is red for ten ticks and stays', () {
    final CreatureLife life = CreatureLife();
    expect(life.at(20, 0).health, 20);
    expect(life.hit(20, 1000), isTrue);
    final CreatureState hurt = life.at(20, 1000 + 9 * 50);
    expect(hurt.health, 17);
    expect(hurt.damage, 3);
    expect(hurt.isHurt, isTrue);
    expect(hurt.moves, isTrue);
    final CreatureState later = life.at(20, 1000 + 10 * 50);
    expect(later.health, 17);
    expect(later.isHurt, isFalse);
    expect(later.moves, isFalse);
  });

  test('the last hit takes what is left, and it falls for twenty ticks', () {
    final CreatureLife life = CreatureLife();
    life
      ..hit(4, 0)
      ..hit(4, 100);
    final CreatureState falls = life.at(4, 100 + 5 * 50);
    expect(falls.health, 0);
    expect(falls.damage, 1);
    expect(falls.dying, 5);
    // Nothing hits a dead one.
    expect(life.hit(4, 400), isFalse);
    final CreatureState next = life.at(4, 100 + CreatureLife.backAfter * 50);
    expect(next.health, 4);
    expect(next.dying, isNull);
    expect(life.hit(4, 100 + CreatureLife.backAfter * 50), isTrue);
  });

  test('another health brings another creature', () {
    final CreatureLife life = CreatureLife()..hit(20, 0);
    expect(life.at(10, 50).health, 10);
  });

  test('while the clock stands a hit is over at once', () {
    final CreatureLife life = CreatureLife()..hit(20, 0);
    expect(life.at(20, 0, plays: false).health, 17);
    expect(life.at(20, 0, plays: false).isHurt, isFalse);
  });

  test('it sneaks for two seconds', () {
    final CreatureLife life = CreatureLife();
    expect(life.sneaks(0), isFalse);
    life.sneak(500);
    expect(life.sneaks(2499), isTrue);
    expect(life.sneaks(2500), isFalse);
  });
}
