import '../math/vector3.dart';

enum Face {
  down(0, -1, 0, 0.5),
  up(0, 1, 0, 1),
  north(0, 0, -1, 0.8),
  south(0, 0, 1, 0.8),
  west(-1, 0, 0, 0.6),
  east(1, 0, 0, 0.6);

  const Face(this.x, this.y, this.z, this.shade);

  final int x;
  final int y;
  final int z;

  /// How bright the client draws a side that looks this way.
  final double shade;

  Vector3 get normal => Vector3(x.toDouble(), y.toDouble(), z.toDouble());
}

/// One side of a block model, inside the unit cube of its block.
final class BlockQuad {
  const BlockQuad({
    required this.corners,
    required this.uvs,
    required this.face,
    this.cull,
    this.colour = 0xFFFFFFFF,
    this.sheet = 0,
    this.layer = 0,
    this.shaded = true,
    this.smooth = true,
  });

  /// Four places, clockwise as seen from outside.
  final List<double> corners;

  /// Four texture places from 0 to 1 of the sheet.
  final List<double> uvs;

  /// The way it looks, or the nearest one.
  final Face face;

  /// Not drawn when the block on this side hides it.
  final Face? cull;

  final int colour;

  /// Which of the sheets of the ground.
  final int sheet;

  /// Over another quad in the same plane.
  final int layer;

  final bool shaded;

  /// Darkens towards corners; models can turn that off.
  final bool smooth;
}

/// What stands in one place. Make one per block state and use it again.
final class StageBlock {
  const StageBlock({
    required this.quads,
    this.full = false,
    this.shades = false,
    this.dims = 0,
    this.glows = 0,
    this.joins,
    this.boxes,
  });

  /// A solid cube nobody can look through.
  const StageBlock.solid(List<BlockQuad> quads, {int glows = 0})
    : this(quads: quads, full: true, shades: true, dims: 15, glows: glows);

  final List<BlockQuad> quads;

  /// Hides what touches it.
  final bool full;

  /// Darkens the corners beside it, as every full cube but glass does.
  final bool shades;

  /// Light it takes away, 0 to 15.
  final int dims;

  /// Light it gives, 0 to 15.
  final int glows;

  /// Sides between two blocks with the same mark are not drawn: water, glass.
  final Object? joins;

  /// What a walker bumps into, inside the unit cube. Null is the whole cube for
  /// a block that is [full] or [shades], and nothing for any other.
  final List<Bounds3>? boxes;

  static const List<Bounds3> _cube = <Bounds3>[
    Bounds3(Vector3.zero, Vector3(1, 1, 1)),
  ];

  List<Bounds3> get solid =>
      boxes ?? (full || shades ? _cube : const <Bounds3>[]);
}

abstract interface class BlockVolume {
  /// Null where there is air.
  StageBlock? blockAt(int x, int y, int z);
}

/// Whole blocks; the upper limits are outside.
final class BlockBox {
  const BlockBox(
    this.minX,
    this.minY,
    this.minZ,
    this.maxX,
    this.maxY,
    this.maxZ,
  );

  final int minX;
  final int minY;
  final int minZ;
  final int maxX;
  final int maxY;
  final int maxZ;

  int get width => maxX - minX;
  int get height => maxY - minY;
  int get depth => maxZ - minZ;

  bool contains(int x, int y, int z) =>
      x >= minX && x < maxX && y >= minY && y < maxY && z >= minZ && z < maxZ;
}

/// One of [count] versions of a block, always the same one at a place.
int variantAt(int x, int y, int z, int count) {
  int h = (x * 73856093) ^ (y * 19349663) ^ (z * 83492791);
  h &= 0x7FFFFFFF;
  h ^= h >> 13;
  h = (h & 0xFFFFF) * 1103 + 12345;
  return (h >> 7) % count;
}
