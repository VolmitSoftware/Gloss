import 'dart:math' as math;
import 'dart:typed_data';

import '../math/vector3.dart';
import '../mesh/mesh.dart';
import '../sky/stage_sky.dart';
import 'block_grid.dart';
import 'ground_mesher.dart';
import 'stage_block.dart';

/// A texture the ground draws from.
final class GroundSheet {
  const GroundSheet(this.texture, {this.seeThrough = false});

  final String texture;

  /// Water and stained glass, drawn after everything solid.
  final bool seeThrough;
}

/// One kind of land from the edge of the box to the fog.
final class GroundPlain {
  const GroundPlain({
    required this.tile,
    this.texture = 'blocks',
    this.tint = 0xFFFFFFFF,
    this.y = 0,
    this.turned = true,
  });

  final String texture;

  /// Left, top, right and bottom of the tile, 0 to 1.
  final List<double> tile;

  final int tint;

  /// Height of its surface.
  final double y;

  /// Turns each tile by its place, as the client does with grass and sand.
  final bool turned;
}

final class GroundPart {
  GroundPart(this.box) : bounds = boundsOf(box);

  final BlockBox box;
  final Bounds3 bounds;

  /// Null until it has been worked out.
  Map<int, Mesh>? meshes;
}

/// The side of a block a ray meets.
final class BlockHit {
  const BlockHit(this.x, this.y, this.z, this.face, this.distance);

  final int x;
  final int y;
  final int z;
  final Face face;
  final double distance;
}

/// The land of a stage. Its parts are worked out when they come into view.
final class Ground {
  Ground({
    required BlockVolume blocks,
    required BlockBox box,
    this.sheets = const <GroundSheet>[GroundSheet('blocks')],
    this.plain,
  }) : grid = BlockGrid(blocks, box, plainY: plain?.y.ceil()) {
    _mesher = GroundMesher(grid);
    for (int y = box.minY; y < box.maxY; y += _side) {
      for (int z = box.minZ; z < box.maxZ; z += _side) {
        for (int x = box.minX; x < box.maxX; x += _side) {
          parts.add(
            GroundPart(
              BlockBox(
                x,
                y,
                z,
                math.min(x + _side, box.maxX),
                math.min(y + _side, box.maxY),
                math.min(z + _side, box.maxZ),
              ),
            ),
          );
        }
      }
    }
  }

  static const int _side = 16;

  final BlockGrid grid;
  final List<GroundSheet> sheets;
  final GroundPlain? plain;
  final List<GroundPart> parts = <GroundPart>[];
  late final GroundMesher _mesher;

  BlockBox get box => grid.box;

  Map<int, Mesh> meshesOf(GroundPart part) =>
      part.meshes ??= _mesher.mesh(part.box);

  StageLight lightAt(Vector3 place) =>
      grid.lightAt(place.x.floor(), place.y.floor(), place.z.floor());

  /// Reads one place again. Only parts it touches, or whose light it changes,
  /// are worked out again.
  void changed(int x, int y, int z) {
    final Uint8List before = grid.change(x, y, z);
    for (final GroundPart part in parts) {
      if (part.meshes == null) continue;
      final BlockBox box = part.box;
      final bool near =
          x >= box.minX - 2 &&
          x < box.maxX + 2 &&
          y >= box.minY - 2 &&
          y < box.maxY + 2 &&
          z >= box.minZ - 2 &&
          z < box.maxZ + 2;
      if (near || _lightDiffers(box, before)) part.meshes = null;
    }
  }

  bool _lightDiffers(BlockBox box, Uint8List before) {
    for (int y = box.minY - 1; y <= box.maxY; y++) {
      for (int z = box.minZ - 1; z <= box.maxZ; z++) {
        int index = grid.indexOf(box.minX - 1, y, z);
        for (int x = box.minX - 1; x <= box.maxX; x++, index++) {
          if (before[index] != grid.light[index]) return true;
        }
      }
    }
    return false;
  }

  /// The top of the highest solid block at or below [from], where a shadow
  /// falls. Null over a hole.
  double? surfaceBelow(double x, double z, double from) {
    final int bx = x.floor(), bz = z.floor();
    for (int y = (from + 0.01).floor() - 1; y >= box.minY; y--) {
      if (!box.contains(bx, y, bz)) break;
      if (grid.shades(grid.indexOf(bx, y, bz))) return y + 1.0;
    }
    final double? land = plain?.y;
    final bool outside = !box.contains(bx, box.minY, bz);
    return land != null && outside && land <= from + 0.01 ? land : null;
  }

  /// The boxes a walker bumps into.
  List<Bounds3> solidsIn(Bounds3 area) {
    final List<Bounds3> out = <Bounds3>[];
    final GroundPlain? land = plain;
    for (int y = area.min.y.floor() - 1; y <= area.max.y.floor(); y++) {
      for (int z = area.min.z.floor(); z <= area.max.z.floor(); z++) {
        for (int x = area.min.x.floor(); x <= area.max.x.floor(); x++) {
          final Vector3 at = Vector3(x * 1.0, y * 1.0, z * 1.0);
          if (box.contains(x, y, z)) {
            for (final Bounds3 one
                in grid.blockAt(x, y, z)?.solid ?? const <Bounds3>[]) {
              out.add(Bounds3(one.min + at, one.max + at));
            }
          } else if (land != null && y < land.y) {
            out.add(
              Bounds3(at, Vector3(x + 1, math.min(y + 1, land.y), z + 1)),
            );
          }
        }
      }
    }
    return out;
  }

  /// Follows a ray from block to block.
  BlockHit? meets(Ray3 ray, {double furthest = 256}) {
    final Vector3 from = ray.origin, way = ray.direction;
    int x = from.x.floor(), y = from.y.floor(), z = from.z.floor();
    final int stepX = way.x < 0 ? -1 : 1, stepY = way.y < 0 ? -1 : 1;
    final int stepZ = way.z < 0 ? -1 : 1;
    double next(double at, double by, int cell, int step) =>
        by == 0 ? double.infinity : (cell + (step > 0 ? 1 : 0) - at) / by;
    double nextX = next(from.x, way.x, x, stepX);
    double nextY = next(from.y, way.y, y, stepY);
    double nextZ = next(from.z, way.z, z, stepZ);
    final double perX = way.x == 0 ? double.infinity : (1 / way.x).abs();
    final double perY = way.y == 0 ? double.infinity : (1 / way.y).abs();
    final double perZ = way.z == 0 ? double.infinity : (1 / way.z).abs();
    final double? land = plain?.y;
    double distance = 0;
    while (distance < furthest) {
      Face face;
      if (nextX < nextY && nextX < nextZ) {
        distance = nextX;
        nextX += perX;
        x += stepX;
        face = stepX > 0 ? Face.west : Face.east;
      } else if (nextY < nextZ) {
        distance = nextY;
        nextY += perY;
        y += stepY;
        face = stepY > 0 ? Face.down : Face.up;
      } else {
        distance = nextZ;
        nextZ += perZ;
        z += stepZ;
        face = stepZ > 0 ? Face.north : Face.south;
      }
      if (box.contains(x, y, z)) {
        final BlockHit? hit = _inBlock(ray, x, y, z, face);
        if (hit != null) return hit;
      } else if (land != null && y < land) {
        return BlockHit(x, y, z, face, distance);
      }
    }
    return null;
  }

  BlockHit? _inBlock(Ray3 ray, int x, int y, int z, Face face) {
    final StageBlock? block = grid.blockAt(x, y, z);
    if (block == null) return null;
    final Vector3 at = Vector3(x * 1.0, y * 1.0, z * 1.0);
    double? nearest;
    for (final Bounds3 one in block.solid) {
      final double? hit = ray.meets(Bounds3(one.min + at, one.max + at));
      if (hit != null && (nearest == null || hit < nearest)) nearest = hit;
    }
    return nearest == null ? null : BlockHit(x, y, z, face, nearest);
  }
}
