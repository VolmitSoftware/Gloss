import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../model/gloss_hologram.dart';
import '../model/gloss_marker.dart';
import '../model/gloss_waypoint.dart';
import '../model/runtime_panel_definition.dart';
import '../stage/world_meadow.dart';
import '../state/document_reading.dart';
import 'world_documents.dart';

/// Where a document says that it stands, in the numbers of its file.
final class WrittenPlace {
  const WrittenPlace(
    this.id, {
    required this.world,
    required this.at,
    this.marksGround = false,
    this.faces,
  });

  /// The id of the document in the workspace.
  final String id;

  /// By its folder on the server, such as `world_nether`.
  final String world;
  final Vector3 at;

  /// Whether [at] is on the ground and not over it.
  final bool marksGround;

  /// The way it looks, in degrees of the game. Null for what looks at everyone.
  final double? faces;

  static WrittenPlace? of(DocumentReading reading) {
    WrittenPlace? standing(GlossMarkerAnchor anchor) => switch ((
      anchor.world,
      anchor.x,
      anchor.y,
      anchor.z,
    )) {
      (final String world, final double x, final double y, final double z) =>
        WrittenPlace(
          reading.id,
          world: worldFolder(world),
          at: Vector3(x, y, z),
          marksGround: true,
        ),
      _ => null,
    };

    return switch (reading.model) {
      final GlossHologramDoc hologram => WrittenPlace(
        reading.id,
        world: worldFolder(hologram.anchor.world),
        at: Vector3(
          hologram.anchor.position[0],
          hologram.anchor.position[1],
          hologram.anchor.position[2],
        ),
        faces: hologram.yaw,
      ),
      final GlossMarkerDoc marker => standing(marker.anchor),
      final GlossWaypointDoc waypoint => standing(waypoint.anchor),
      _ => switch (WorldDocuments.boardOf(reading)) {
        final RuntimePanelDefinition board
            when board.follow.mode == RuntimePanelFollowMode.none =>
          WrittenPlace(
            reading.id,
            world: worldFolder(board.transform.worldKey),
            at: Vector3(
              board.transform.x,
              board.transform.y,
              board.transform.z,
            ),
            // Its yaw is that of the player whom it was opened for.
            faces: board.transform.yaw + 180,
          ),
        _ => null,
      },
    };
  }
}

/// The folder of a world that is named by its key, as a new server has them.
String worldFolder(String world) => switch (world) {
  'minecraft:overworld' => 'world',
  'minecraft:the_nether' => 'world_nether',
  'minecraft:the_end' => 'world_the_end',
  _ => world.startsWith('minecraft:') ? world.substring(10) : world,
};

/// How the world of the page lies in the world of the server.
///
/// The middle of what stands together comes to the middle of the meadow, and
/// what has no place in its file stands around the start of the player.
final class WorldPlaces {
  WorldPlaces._(
    this.world,
    this.standing,
    this.origin,
    this.start,
    this.middle,
    this._isFree,
  );

  /// Lays the biggest group of [places] in [world] on the meadow, or the one
  /// with the document [near] in it. [isFree] says whether somebody can stand
  /// at a point of the meadow.
  factory WorldPlaces.of(
    Iterable<WrittenPlace> places, {
    required String world,
    String? near,
    bool Function(Vector3 feet) isFree = _everywhere,
  }) {
    final List<WrittenPlace> here = <WrittenPlace>[
      for (final WrittenPlace place in places)
        if (place.world == world) place,
    ];
    final List<WrittenPlace> group = _group(here, near);
    if (group.isEmpty) {
      return WorldPlaces._(
        world,
        const <String, Vector3>{},
        Vector3.zero,
        const Vector3(0.5, 0, 0.5 + _before),
        const Vector3(0.5, 1, 0.5),
        isFree,
      );
    }
    final Vector3 origin = _originOf(group);
    final Map<String, Vector3> standing = <String, Vector3>{
      for (final WrittenPlace place in here) place.id: place.at - origin,
    };
    double high = 0;
    for (final WrittenPlace place in group) {
      final double y = place.at.y - origin.y;
      high += (place.marksGround ? y + 1.6 : y + .4) / group.length;
    }
    // The one in the middle decides from where he looks.
    double yaw = 0, nearest = double.infinity;
    for (final WrittenPlace place in group) {
      final double far = _across(place.at - origin, MeadowPlace.spawn);
      if (place.faces case final double faces when far < nearest) {
        nearest = far;
        yaw = faces;
      }
    }
    final bool isRow = group.length > 1;
    final Vector3 past = isRow
        ? _around(MeadowPlace.spawn, yaw - 90, _past)
        : MeadowPlace.spawn;
    return WorldPlaces._(
      world,
      standing,
      origin,
      _startOf(yaw, standing.values, isFree, isRow: isRow),
      past + Vector3(0, high - _under, 0),
      isFree,
    );
  }

  /// The same ground under [places] as they are written now, with room again for
  /// what has no place.
  WorldPlaces following(Iterable<WrittenPlace> places) => WorldPlaces._(
    world,
    <String, Vector3>{
      for (final WrittenPlace place in places)
        if (place.world == world) place.id: place.at - origin,
    },
    origin,
    start,
    middle,
    _isFree,
  );

  static const double _together = 48, _before = 7, _apart = 2.5;

  /// Before several documents he stands farther away, [_aside] degrees to the
  /// right of them, and looks a little past the middle. So they do not hide one
  /// another.
  static const double _beforeRow = 8.6, _aside = 12, _past = .8;

  /// He looks this much lower than where they hang, at what stands under them.
  static const double _under = 1.6;
  static bool _everywhere(Vector3 _) => true;

  /// The folder of the world on the server.
  final String world;
  final bool Function(Vector3 feet) _isFree;

  /// Every document with a place in this world, in blocks of the meadow.
  final Map<String, Vector3> standing;

  /// What the block in the middle of the meadow is on the server, with the
  /// height of the ground.
  final Vector3 origin;

  /// Where the player comes in, and what he looks at.
  final Vector3 start, middle;

  Vector3 toMeadow(Vector3 written) => written - origin;
  Vector3 toServer(Vector3 here) => here + origin;

  /// The way he looks there, in degrees of the game.
  late final double heading =
      math.atan2(start.x - middle.x, middle.z - start.z) * 180 / math.pi;

  // --- groups -------------------------------------------------------------------

  static double _across(Vector3 a, Vector3 b) {
    final double x = a.x - b.x, z = a.z - b.z;
    return math.sqrt(x * x + z * z);
  }

  /// Everything that hangs together by less than 48 blocks.
  static List<WrittenPlace> _group(List<WrittenPlace> places, String? near) {
    final List<WrittenPlace> left = places.toList();
    List<WrittenPlace> best = const <WrittenPlace>[];
    while (left.isNotEmpty) {
      final List<WrittenPlace> group = <WrittenPlace>[left.removeAt(0)];
      for (int at = 0; at < group.length; at++) {
        left.removeWhere((WrittenPlace place) {
          final bool joins = _across(place.at, group[at].at) < _together;
          if (joins) group.add(place);
          return joins;
        });
      }
      if (near != null && group.any((WrittenPlace it) => it.id == near)) {
        return group;
      }
      if (group.length > best.length) best = group;
    }
    return best;
  }

  /// Whole blocks, so that everything keeps its place on its own block.
  static Vector3 _originOf(List<WrittenPlace> group) {
    double lowest = double.infinity, floor = double.infinity;
    double west = double.infinity, east = -double.infinity;
    double north = double.infinity, south = -double.infinity;
    for (final WrittenPlace place in group) {
      west = math.min(west, place.at.x);
      east = math.max(east, place.at.x);
      north = math.min(north, place.at.z);
      south = math.max(south, place.at.z);
      if (place.marksGround) {
        floor = math.min(floor, place.at.y);
      } else {
        lowest = math.min(lowest, place.at.y);
      }
    }
    // What hangs lower than every mark on the ground says that those stand on
    // something.
    final double ground = floor <= lowest ? floor : lowest - 1;
    return Vector3(
      ((west + east) / 2).floorToDouble(),
      ground.floorToDouble(),
      ((north + south) / 2).floorToDouble(),
    );
  }

  static Vector3 _startOf(
    double yaw,
    Iterable<Vector3> standing,
    bool Function(Vector3 feet) isFree, {
    required bool isRow,
  }) {
    final double from = isRow ? yaw - _aside : yaw;
    final double far = isRow ? _beforeRow : _before;
    for (int turn = 0; turn < 12; turn++) {
      final Vector3 spot = _around(MeadowPlace.spawn, from + _fan(turn), far);
      if (isFree(spot) &&
          standing.every((Vector3 it) => _across(it, spot) >= 1.5)) {
        return spot;
      }
    }
    return _around(MeadowPlace.spawn, from, far);
  }

  static Vector3 _around(Vector3 middle, double yaw, double far) {
    final double turned = yaw * math.pi / 180;
    return middle + Vector3(-math.sin(turned) * far, 0, math.cos(turned) * far);
  }

  /// 0, 30, -30, 60, -60 and so on.
  static double _fan(int turn, [double step = 30]) =>
      (turn.isOdd ? 1 : -1) * ((turn + 1) ~/ 2) * step;

  // --- what has no place in its file ------------------------------------------------

  final List<Vector3> _taken = <Vector3>[];

  /// The point [ahead] of the start and to its [right].
  Vector3 at(double ahead, double right) => _turned(ahead, right, 0);

  Vector3 _turned(double ahead, double right, double turned) => _around(
    start,
    heading + math.atan2(right, ahead) * 180 / math.pi + turned,
    math.sqrt(ahead * ahead + right * right),
  );

  /// Takes [spot] when nothing stands there. [apart] is kept from what was put
  /// into the meadow before.
  bool takes(Vector3 spot, {double apart = 1.2, double clear = _apart}) {
    if (!_isFree(spot) ||
        standing.values.any((Vector3 it) => _across(it, spot) < clear) ||
        _taken.any((Vector3 it) => _across(it, spot) < apart)) {
      return false;
    }
    _taken.add(spot);
    return true;
  }

  /// A free spot [ahead] of the start and to its [right], or the next one as
  /// far away. It is taken then.
  Vector3 spot(
    double ahead,
    double right, {
    double apart = 1.2,
    double clear = _apart,
  }) {
    for (int turn = 0; turn < 12; turn++) {
      final Vector3 spot = _turned(ahead, right, _fan(turn, 15));
      if (takes(spot, apart: apart, clear: clear)) return spot;
    }
    final Vector3 spot = at(ahead, right);
    _taken.add(spot);
    return spot;
  }

  /// The way from [from] to [to], in degrees of the game.
  static double yawTo(Vector3 from, Vector3 to) =>
      math.atan2(from.x - to.x, to.z - from.z) * 180 / math.pi;

  static double distance(Vector3 a, Vector3 b) => _across(a, b);
}
