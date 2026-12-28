import 'dart:math' as math;

import 'package:block_stage/block_stage.dart' show Bounds3, Vector3;

/// A block of the meadow by its lowest corner.
typedef BlockCell = ({int x, int y, int z});

/// The blocks that the player can take away, and those he puts there.
final class WorldWall {
  final Map<BlockCell, String> _blocks = <BlockCell, String>{};

  /// What stands there, by the name of its block without `minecraft:`.
  Map<BlockCell, String> get blocks => _blocks;

  static const int _wide = 3, _high = 3;

  /// Puts up a wall across the look [heading], the middle of its lowest row at
  /// [middle]. The first of [materials] come where he looks first.
  void build(
    Vector3 middle,
    double heading, {
    List<String> materials = const <String>[],
  }) {
    _blocks.clear();
    final bool alongX = math.cos(heading * math.pi / 180).abs() > .7;
    final int x = middle.x.floor(), z = middle.z.floor();
    for (final (int at, (int right, int up)) in _order.indexed) {
      final BlockCell cell = (
        x: x + (alongX ? right : 0),
        y: up,
        z: z + (alongX ? 0 : right),
      );
      _blocks[cell] = at < materials.length ? materials[at] : _usual[at % 3];
    }
  }

  static const List<String> _usual = <String>[
    'stone_bricks',
    'stone_bricks',
    'mossy_stone_bricks',
  ];

  /// From the height of the eyes outwards.
  static final List<(int, int)> _order =
      <(int, int)>[
        for (int up = 0; up < _high; up++)
          for (int right = 0; right < _wide; right++) (right - 1, up),
      ]..sort(((int, int) a, (int, int) b) {
        double far((int, int) it) =>
            it.$1.abs() + (it.$2 - 1).abs() + it.$1 * .1 + it.$2 * .01;
        return far(a).compareTo(far(b));
      });

  /// The whole block that [point] of its surface belongs to, or the one in
  /// front of it that is seen from [eyes].
  static BlockCell cellAt(Vector3 point, Vector3 eyes, {bool before = false}) {
    // Only the axis on whose side it lies is close to a whole number.
    double off(double value) => (value - value.roundToDouble()).abs();
    final double x = off(point.x), y = off(point.y), z = off(point.z);
    final double least = math.min(x, math.min(y, z));
    double step(double at, double eye) => (at > eye) != before ? .5 : -.5;
    return (
      x:
          (least == x
                  ? point.x.roundToDouble() + step(point.x, eyes.x)
                  : point.x)
              .floor(),
      y:
          (least == y
                  ? point.y.roundToDouble() + step(point.y, eyes.y)
                  : point.y)
              .floor(),
      z:
          (least == z
                  ? point.z.roundToDouble() + step(point.z, eyes.z)
                  : point.z)
              .floor(),
    );
  }

  static Bounds3 boxOf(BlockCell cell) {
    final Vector3 low = Vector3(
      cell.x.toDouble(),
      cell.y.toDouble(),
      cell.z.toDouble(),
    );
    return Bounds3(low, low + const Vector3(1, 1, 1));
  }

  Iterable<Bounds3> solidsIn(Bounds3 area) =>
      _blocks.keys.map(boxOf).where((Bounds3 box) => _touch(box, area));

  static bool _touch(Bounds3 a, Bounds3 b) =>
      a.min.x < b.max.x &&
      a.max.x > b.min.x &&
      a.min.y < b.max.y &&
      a.max.y > b.min.y &&
      a.min.z < b.max.z &&
      a.max.z > b.min.z;

  /// The block that was there, or null.
  String? take(BlockCell cell) => _blocks.remove(cell);

  /// Puts [material] there unless a block is there or [body] stands in it.
  bool put(BlockCell cell, String material, {required Bounds3 body}) {
    if (cell.y < 0 || _blocks.containsKey(cell) || _touch(boxOf(cell), body)) {
      return false;
    }
    _blocks[cell] = material;
    return true;
  }
}
