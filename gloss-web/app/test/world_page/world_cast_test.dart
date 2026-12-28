import 'package:block_stage/block_stage.dart' show Vector3;
import 'package:gloss_editor/world/example_set.dart';
import 'package:gloss_editor/world/world_cast.dart';
import 'package:gloss_editor/world/world_documents.dart';
import 'package:gloss_editor/world/world_places.dart';
import 'package:test/test.dart';

import 'world_fixture.dart';

WorldCast castOf(Set<String> kinds) {
  final WorldDocuments documents = WorldDocuments(
    storeOf(
      ExampleSet.documents.where((ExampleDocument it) => kinds.contains(it.$1)),
    ),
  );
  return WorldCast.of(
    documents,
    WorldPlaces.of(const <WrittenPlace>[], world: 'world'),
  );
}

void main() {
  test('only what the documents need comes into the meadow', () {
    final WorldCast holograms = castOf(const <String>{'hologram'});
    expect(holograms.people, isEmpty);
    expect(holograms.mobs, isEmpty);
    expect(holograms.items, isEmpty);
    final WorldCast names = castOf(const <String>{'nametag'});
    expect(names.people.map((WorldPerson it) => it.who.name), <String>[
      'Alex',
      'Morgan',
      'Steve',
    ]);
    expect(names.mobs, isEmpty);
    expect(castOf(const <String>{'realDrops'}).items, hasLength(3));
  });

  test('people look at the start of the player and Steve sneaks a while', () {
    final WorldCast cast = castOf(const <String>{'nametag'});
    final WorldPerson steve = cast.people.last;
    expect(
      <bool>[for (int tick = 0; tick < 480; tick += 40) steve.sneaks(tick)],
      <bool>[
        false, false, true, true, false, false, //
        false, false, true, true, false, false,
      ],
    );
    expect(cast.people.first.sneaks(100), isFalse);
  });

  test('an animal goes its way without a jump and rests in between', () {
    const MobWalk walk = MobWalk(.1377, 3);
    const Vector3 home = Vector3(4, 0, 4);
    Vector3 before = walk.at(home, 0).feet;
    int resting = 0;
    for (int tick = 1; tick <= 1600; tick++) {
      final MobStep step = walk.at(home, tick.toDouble());
      final double went = (step.feet - before).length;
      expect(went, lessThan(.1378), reason: 'tick $tick');
      expect((step.feet - home).length, lessThan(2.01));
      expect(step.walk.speed, inInclusiveRange(0, 1));
      if (went == 0) resting++;
      before = step.feet;
    }
    expect(resting, greaterThan(800));
    expect(walk.at(home, 700).feet, isNot(home));
  });

  test('an animal steps aside for the player', () {
    final WorldMob pig = WorldMob(
      'pig',
      'pig',
      const Vector3(4, 0, 4),
      const MobWalk(.1, 3),
    );
    expect(pig.at(0, const Vector3(9, 0, 9)).feet, const Vector3(4, 0, 4));
    for (final Vector3 feet in const <Vector3>[
      Vector3(4, 0, 4),
      Vector3(4.3, 0, 3.8),
    ]) {
      expect((pig.at(0, feet).feet - feet).length, closeTo(1.2, 1e-9));
    }
  });
}
