import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/world/world_places.dart';
import 'package:test/test.dart';

WrittenPlace _hologram(
  String id,
  double x,
  double y,
  double z, {
  String world = 'world',
  double faces = 0,
}) => WrittenPlace(id, world: world, at: Vector3(x, y, z), faces: faces);

WrittenPlace _marker(String id, double x, double y, double z) =>
    WrittenPlace(id, world: 'world', at: Vector3(x, y, z), marksGround: true);

void _expectAt(Vector3 at, double x, double y, double z) {
  expect(at.x, closeTo(x, 1e-6));
  expect(at.y, closeTo(y, 1e-6));
  expect(at.z, closeTo(z, 1e-6));
}

void main() {
  test('one hologram hangs over the middle, one block above the ground', () {
    final WorldPlaces places = WorldPlaces.of(<WrittenPlace>[
      _hologram('a', 100.5, 73, -200.5),
    ], world: 'world');
    _expectAt(places.standing['a']!, .5, 1, .5);
    _expectAt(places.start, .5, 0, 7.5);
    expect(places.heading.abs(), closeTo(180, 1e-6));
    _expectAt(places.toServer(places.standing['a']!), 100.5, 73, -200.5);
  });

  test('the lowest marker is the ground', () {
    final WorldPlaces places = WorldPlaces.of(<WrittenPlace>[
      _hologram('board', .5, 73, 6.5),
      _hologram('words', -6, 73, 6),
      _marker('garden', 6, 71, 8),
    ], world: 'world');
    expect(places.origin.y, 71);
    expect(places.standing['garden']!.y, 0);
    expect(places.standing['board']!.y, 2);
  });

  test('a hologram under every marker shows how high those stand', () {
    final WorldPlaces places = WorldPlaces.of(<WrittenPlace>[
      _hologram('door', 0, 66, 0),
      _marker('tower', 6, 120, 8),
    ], world: 'world');
    expect(places.standing['door']!.y, 1);
    expect(places.standing['tower']!.y, 55);
  });

  test('the biggest group that hangs together is laid on the meadow', () {
    final List<WrittenPlace> written = <WrittenPlace>[
      _hologram('alone', 900, 70, 900),
      _hologram('a', 0, 70, 0),
      _hologram('b', 40, 70, 0),
      _hologram('c', 80, 70, 0),
      _hologram('nether', 0, 70, 0, world: 'world_nether'),
    ];
    final WorldPlaces places = WorldPlaces.of(written, world: 'world');
    expect(places.standing['b']!.x, closeTo(0, 1));
    expect(places.standing['alone']!.x, greaterThan(800));
    expect(places.standing.containsKey('nether'), isFalse);
    final WorldPlaces other = WorldPlaces.of(
      written,
      world: 'world',
      near: 'alone',
    );
    _expectAt(other.standing['alone']!, 0, 1, 0);
  });

  test('the player starts before the first hologram', () {
    // It looks to the west, so he stands in the west of it.
    final WorldPlaces places = WorldPlaces.of(<WrittenPlace>[
      _hologram('a', .5, 73, .5, faces: 90),
    ], world: 'world');
    _expectAt(places.start, -6.5, 0, .5);
    expect(places.heading, closeTo(-90, 1e-6));
    // Ahead is east then, and south is to the right.
    _expectAt(places.spot(5, 3), -1.5, 0, 3.5);
  });

  test('before several documents he stands to the right and looks past', () {
    final WorldPlaces places = WorldPlaces.of(<WrittenPlace>[
      _hologram('left', -5.5, 73, .5),
      _hologram('right', 6.5, 73, .5),
    ], world: 'world');
    expect(places.start.x, greaterThan(1));
    expect(places.start.z, greaterThan(8));
    // Straight at the middle would turn him farther to the left.
    expect(places.heading, inExclusiveRange(168, 180));
  });

  test('things around the start keep away from places and from each other', () {
    final WorldPlaces places = WorldPlaces.of(<WrittenPlace>[
      _hologram('a', .5, 73, .5),
    ], world: 'world');
    _expectAt(places.spot(5, 3), 3.5, 0, 2.5);
    final Vector3 second = places.spot(5, 3);
    expect(WorldPlaces.distance(second, places.start), closeTo(5.831, .001));
    expect(
      WorldPlaces.distance(second, const Vector3(3.5, 0, 2.5)),
      greaterThan(1.2),
    );
    final Vector3 beside = places.spot(8, 0);
    expect(
      WorldPlaces.distance(beside, const Vector3(.5, 0, .5)),
      greaterThanOrEqualTo(2.5),
    );
  });

  test('nothing is put where nobody can stand', () {
    final WorldPlaces places = WorldPlaces.of(
      const <WrittenPlace>[],
      world: 'world',
      isFree: (Vector3 feet) => feet.x < 1,
    );
    expect(places.spot(5, 3).x, lessThan(1));
  });

  test('names worlds by their folders', () {
    expect(worldFolder('minecraft:overworld'), 'world');
    expect(worldFolder('minecraft:the_nether'), 'world_nether');
    expect(worldFolder('minecraft:arena'), 'arena');
    expect(worldFolder('spawn'), 'spawn');
  });
}
