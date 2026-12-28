import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../mc/rigs/mc_poses.dart' show McWalk;
import '../model/gloss_surface_subscription.dart';
import '../model/model.dart';
import '../stage/sample.dart';
import '../stage/world_life.dart';
import 'world_documents.dart';
import 'world_items.dart' show stackNamed;
import 'world_places.dart';

/// Another player in the meadow.
final class WorldPerson {
  WorldPerson(this.key, this.who, this.feet, this.yaw, {this.sneaksAt});

  /// `alex`, which starts the keys of everything that belongs to him.
  final String key;
  final Sample who;
  final Vector3 feet;
  final double yaw;

  /// The tick of every [round] at which he sneaks for [_low] ticks.
  final int? sneaksAt;
  static const int round = 240, _low = 80;

  final CreatureLife life = CreatureLife();

  bool sneaks(int tick) => switch (sneaksAt) {
    null => false,
    final int from => (tick - from) % round < _low,
  };
}

/// An animal or a monster that walks about.
final class WorldMob {
  WorldMob(this.key, this.type, this.home, this._way);

  final String key, type;
  final Vector3 home;
  final MobWalk _way;
  final CreatureLife life = CreatureLife();

  /// Where it is at [tick]. It steps aside for a player at [feet].
  MobStep at(double tick, Vector3 feet) {
    final MobStep step = _way.at(home, tick);
    final double x = step.feet.x - feet.x, z = step.feet.z - feet.z;
    final double far = math.sqrt(x * x + z * z);
    if (far >= _room || step.feet.y != feet.y) return step;
    final double out = far < .01 ? 0 : _room / far;
    return (
      feet: out == 0
          ? feet + const Vector3(_room, 0, 0)
          : Vector3(feet.x + x * out, step.feet.y, feet.z + z * out),
      yaw: step.yaw,
      walk: step.walk,
    );
  }

  static const double _room = 1.2;

  /// What the game gives it.
  double get maxHealth => switch (type) {
    'zombie' => 20,
    'sheep' => 8,
    _ => 10,
  };
}

typedef MobStep = ({Vector3 feet, double yaw, McWalk walk});

/// The way of an animal around its home. Every eight seconds it goes on to
/// another place, so any moment follows from the tick alone.
final class MobWalk {
  const MobWalk(this.speed, this.seed, {this.wait = 0, this.reach = 2});

  /// Blocks per tick.
  final double speed;
  final int seed;

  /// How many ticks after the others it goes on.
  final int wait;

  static const int _every = 160, _turns = 6;

  /// Blocks around its home.
  final double reach;

  Vector3 _placeOf(int leg) {
    if (leg <= 0) return Vector3.zero;
    final math.Random random = math.Random(seed * 7919 + leg);
    final double turn = random.nextDouble() * 2 * math.pi;
    final double far = reach * math.sqrt(.2 + random.nextDouble() * .8);
    return Vector3(math.cos(turn) * far, 0, math.sin(turn) * far);
  }

  double _yawOf(int leg) => leg <= 0
      ? (seed * 97) % 360
      : WorldPlaces.yawTo(_placeOf(leg - 1), _placeOf(leg));

  MobStep at(Vector3 home, double tick) {
    final double own = tick - wait;
    final int leg = math.max(0, (own / _every).floor());
    final Vector3 from = _placeOf(leg - 1), to = _placeOf(leg);
    final double since = math.max(0, own - leg * _every);
    final double far = (to - from).length;
    final double gone = math.min(far, since * speed);
    final double before = _yawOf(leg - 1), after = _yawOf(leg);
    final double turn = (after - before + 540) % 360 - 180;
    return (
      feet: home + (far == 0 ? to : from + (to - from) * (gone / far)),
      yaw: before + turn * math.min(1, since / _turns),
      walk: _walk(since, far / speed),
    );
  }

  /// The legs of the client swing up to their speed and back (`WalkAnimation`):
  /// four tenths of the way with each tick.
  McWalk _walk(double since, double ends) {
    final double most = math.min(1, speed * 4);
    final double on = math.min(since, ends);
    final double left = math.pow(.6, on).toDouble();
    final double swing = most * (1 - left);
    final double steps = most * (on - 1.5 * (1 - left));
    if (since <= ends) return McWalk(steps, swing);
    final double rest = math.pow(.6, since - ends).toDouble();
    return McWalk(steps + swing * 1.5 * (1 - rest), swing * rest);
  }
}

/// A part of the ground that behaviors watch, as WorldGuard has them.
final class WorldRegion {
  const WorldRegion(this.name, this.middle);

  final String name;
  final Vector3 middle;

  /// Blocks from the middle to each side.
  static const double half = 1.5;

  bool holds(Vector3 feet) =>
      (feet.x - middle.x).abs() <= half && (feet.z - middle.z).abs() <= half;
}

/// What the documents of a workspace have something to show on.
final class WorldNeeds {
  const WorldNeeds._(
    this.people,
    this.mobs,
    this.items,
    this.regions,
    this.blocks,
  );

  factory WorldNeeds.of(WorldDocuments documents) {
    bool any<T extends Object>() => documents.readingsOf<T>().isNotEmpty;
    final Set<String> triggers = <String>{};
    final Set<String> regions = <String>{}, blocks = <String>{};
    for (final GlossSurfaceDoc doc in documents.of<GlossSurfaceDoc>().values) {
      for (final GlossSurfaceSubscription event
          in doc.on ?? const <GlossSurfaceSubscription>[]) {
        if (event.trigger case final String trigger) triggers.add(trigger);
      }
    }
    for (final GlossBehaviorDoc doc
        in documents.of<GlossBehaviorDoc>().values) {
      for (final GlossBehaviorEntry entry in doc.on) {
        triggers.add(entry.trigger);
        if (entry.region case final String region when region.isNotEmpty) {
          regions.add(region);
        }
        if (entry.trigger == 'block_break' && entry.material != null) {
          blocks.add(stackNamed(entry.material!).material);
        }
      }
    }
    return WorldNeeds._(
      any<GlossNameplateDoc>() ||
          any<GlossNametagDoc>() ||
          any<GlossBubbleStyleDoc>() ||
          any<GlossChannelDoc>() ||
          any<GlossConnectionsDoc>() ||
          any<GlossTablistDoc>(),
      any<GlossDamageIndicatorsDoc>() ||
          any<GlossEntityOverlaysDoc>() ||
          triggers.contains('damage') ||
          triggers.contains('kill'),
      any<GlossRealDropSettingsDoc>() ||
          triggers.contains('pickup') ||
          triggers.contains('drop'),
      regions.take(_mostRegions).toList(),
      blocks.take(_mostBlocks).toList(),
    );
  }

  static const int _mostRegions = 4, _mostBlocks = 9;

  final bool people, mobs, items;
  final List<String> regions;

  /// What somebody has to break.
  final List<String> blocks;

  @override
  bool operator ==(Object other) =>
      other is WorldNeeds &&
      other.people == people &&
      other.mobs == mobs &&
      other.items == items &&
      other.regions.join('|') == regions.join('|') &&
      other.blocks.join('|') == blocks.join('|');

  @override
  int get hashCode => Object.hash(people, mobs, items, regions.length);
}

/// Everybody and everything that stands in the meadow for documents without a
/// place of their own.
final class WorldCast {
  WorldCast._(
    this.needs,
    this.people,
    this.mobs,
    this.items,
    this.regions,
    this.wall,
  );

  /// Only what [documents] have something to show on is there.
  factory WorldCast.of(WorldDocuments documents, WorldPlaces places) {
    final WorldNeeds needs = WorldNeeds.of(documents);
    WorldMob mob(String type, double ahead, double right, MobWalk walk) =>
        WorldMob(
          type,
          type,
          // It walks through under what hangs there.
          places.spot(ahead, right, apart: 2.4, clear: 0),
          walk,
        );
    // Lies under what hangs there.
    Vector3 item(double ahead, double right) =>
        places.spot(ahead, right, apart: .8, clear: 1);
    return WorldCast._(
      needs,
      needs.people ? _peopleOf(places) : const <WorldPerson>[],
      needs.mobs
          ? <WorldMob>[
              mob('pig', 7, -1.2, const MobWalk(.1377, 3, reach: .7)),
              mob('zombie', -5, 4, const MobWalk(.1165, 5, wait: 60)),
              mob('sheep', -4, -5, const MobWalk(.1165, 8, wait: 110)),
            ]
          : const <WorldMob>[],
      needs.items
          ? <Vector3>[item(6, -3.9), item(4.6, -.5), item(3, 4.8)]
          : const <Vector3>[],
      <WorldRegion>[
        for (final (int at, String name) in needs.regions.indexed)
          WorldRegion(name, places.spot(2.5 + at * 4, -5, apart: 3.4)),
      ],
      places.spot(13, 0),
    )..follow(documents);
  }

  static List<WorldPerson> _peopleOf(WorldPlaces places) {
    WorldPerson person(
      String key,
      Sample who,
      double ahead,
      double right, {
      int? sneaksAt,
    }) {
      final Vector3 feet = places.spot(ahead, right, clear: 1);
      return WorldPerson(
        key,
        who,
        feet,
        WorldPlaces.yawTo(feet, places.start),
        sneaksAt: sneaksAt,
      );
    }

    return <WorldPerson>[
      person('alex', Sample()..name = 'Alex', 8.6, 4.4),
      person(
        'morgan',
        Sample()
          ..name = 'Morgan'
          ..groups = const <String>{'default', 'staff'},
        8,
        1.1,
      ),
      person('steve', Sample()..name = 'Steve', 5, -6, sneaksAt: 80),
    ];
  }

  /// Gives Morgan everything that names and tags ask of somebody.
  void follow(WorldDocuments documents) {
    for (final WorldPerson person in people) {
      if (person.key == 'morgan') person.who.permissions = _asked(documents);
    }
  }

  static Set<String> _asked(WorldDocuments documents) => <String>{
    for (final GlossNametagDoc tag in documents.of<GlossNametagDoc>().values)
      if (tag.select.permission.isNotEmpty) tag.select.permission,
    for (final GlossNameplateDoc plate
        in documents.of<GlossNameplateDoc>().values)
      if (plate.select.permission.isNotEmpty) plate.select.permission,
  };

  final WorldNeeds needs;
  final List<WorldPerson> people;
  final List<WorldMob> mobs;

  /// Where a sword, planks and a slab lie.
  final List<Vector3> items;
  final List<WorldRegion> regions;

  /// The middle of the lowest row of a wall, three blocks wide and high.
  final Vector3 wall;
}
