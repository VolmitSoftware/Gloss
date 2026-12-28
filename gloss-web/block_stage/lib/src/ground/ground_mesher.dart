import '../math/vector3.dart';
import '../mesh/mesh.dart';
import 'block_grid.dart';
import 'stage_block.dart';

/// Makes the meshes of a part of the ground, one per sheet.
final class GroundMesher {
  GroundMesher(this.grid);

  final BlockGrid grid;

  final List<double> _shades = List<double>.filled(4, 1);
  final List<double> _skies = List<double>.filled(4, 15);
  final List<double> _blocks = List<double>.filled(4, 0);

  // Shade, sky and block light of the four corners of the side in work.
  final List<double> _cornerShade = List<double>.filled(4, 1);
  final List<double> _cornerSky = List<double>.filled(4, 15);
  final List<double> _cornerBlock = List<double>.filled(4, 0);

  Map<int, Mesh> mesh(BlockBox part) {
    final Map<int, MeshBuilder> builders = <int, MeshBuilder>{};
    for (int y = part.minY; y < part.maxY; y++) {
      for (int z = part.minZ; z < part.maxZ; z++) {
        int index = grid.indexOf(part.minX, y, z);
        for (int x = part.minX; x < part.maxX; x++, index++) {
          final StageBlock? block = grid.cells[index];
          if (block == null) continue;
          for (final BlockQuad quad in block.quads) {
            if (_hidden(block, quad, index)) continue;
            _light(block, quad, index);
            final double side = quad.shaded ? quad.face.shade : 1;
            for (int i = 0; i < 4; i++) {
              _shades[i] *= side;
            }
            (builders[quad.sheet] ??= MeshBuilder(quads: 256)).quad(
              quad.corners,
              quad.uvs,
              colour: quad.colour,
              layer: quad.layer,
              shades: _shades,
              skies: _skies,
              blocks: _blocks,
              normal: quad.face.normal,
              offsetX: x.toDouble(),
              offsetY: y.toDouble(),
              offsetZ: z.toDouble(),
            );
          }
        }
      }
    }
    return <int, Mesh>{
      for (final MapEntry<int, MeshBuilder> entry in builders.entries)
        entry.key: entry.value.build(),
    };
  }

  int _step(Face face) => face.x + face.z * grid.stepZ + face.y * grid.stepY;

  bool _hidden(StageBlock block, BlockQuad quad, int index) {
    final Face? cull = quad.cull;
    if (cull == null) return false;
    final int next = index + _step(cull);
    if (grid.hides(next)) return true;
    final Object? joins = block.joins;
    return joins != null && grid.cells[next]?.joins == joins;
  }

  static double _across(Face face, List<double> corners, int i) =>
      switch (face) {
        Face.down || Face.up || Face.north || Face.south => corners[i * 3],
        Face.west || Face.east => corners[i * 3 + 2],
      };

  static double _along(Face face, List<double> corners, int i) =>
      switch (face) {
        Face.down || Face.up => corners[i * 3 + 2],
        _ => corners[i * 3 + 1],
      };

  static double _out(Face face, List<double> corners, int i) => switch (face) {
    Face.down || Face.up => corners[i * 3 + 1],
    Face.north || Face.south => corners[i * 3 + 2],
    Face.west || Face.east => corners[i * 3],
  };

  /// A side in the plane of its block takes the light of the place before it.
  bool _onEdge(StageBlock block, BlockQuad quad) {
    final double out = _out(quad.face, quad.corners, 0);
    for (int i = 1; i < 4; i++) {
      if (_out(quad.face, quad.corners, i) != out) return false;
    }
    final bool far = switch (quad.face) {
      Face.up || Face.south || Face.east => out > 0.9999,
      _ => out < 1e-4,
    };
    return far || block.shades;
  }

  void _light(StageBlock block, BlockQuad quad, int index) {
    final bool edge = _onEdge(block, quad);
    if (!quad.smooth || block.glows > 0) {
      final int value = grid.light[edge ? index + _step(quad.face) : index];
      for (int i = 0; i < 4; i++) {
        _shades[i] = 1;
        _skies[i] = (value >> 4).toDouble();
        _blocks[i] = (value & 15).toDouble();
        if (block.glows > _blocks[i]) _blocks[i] = block.glows.toDouble();
      }
      return;
    }
    _corners(quad.face, index, edge);
    for (int i = 0; i < 4; i++) {
      final double a = _across(quad.face, quad.corners, i).clamp(0, 1);
      final double b = _along(quad.face, quad.corners, i).clamp(0, 1);
      _shades[i] = _between(_cornerShade, a, b);
      _skies[i] = _between(_cornerSky, a, b);
      _blocks[i] = _between(_cornerBlock, a, b);
    }
  }

  static double _between(List<double> corners, double a, double b) =>
      (corners[0] * (1 - a) + corners[1] * a) * (1 - b) +
      (corners[2] * (1 - a) + corners[3] * a) * b;

  double _shade(int index) => grid.shades(index) ? 0.2 : 1;

  /// The client's smooth lighting: each corner is the mean of the four places
  /// that meet in it, in the layer before the side.
  void _corners(Face face, int index, bool edge) {
    final int out = _step(face);
    final int base = edge ? index + out : index;
    final int across = switch (face) {
      Face.west || Face.east => grid.stepZ,
      _ => 1,
    };
    final int along = switch (face) {
      Face.down || Face.up => grid.stepZ,
      _ => grid.stepY,
    };
    final int next = index + out;
    final int center = edge || !grid.hides(next) ? next : index;
    final double centerShade = _shade(base);
    // Which of the two neighbours stands in for a corner nobody sees.
    final bool acrossFirst =
        face == Face.down || face == Face.up || face == Face.south;
    for (int corner = 0; corner < 4; corner++) {
      final int a = base + (corner & 1 == 0 ? -across : across);
      final int b = base + (corner & 2 == 0 ? -along : along);
      final bool closed = grid.hides(a + out) && grid.hides(b + out);
      final int diagonal = closed ? (acrossFirst ? a : b) : a + b - base;
      _cornerShade[corner] =
          (_shade(a) + _shade(b) + _shade(diagonal) + centerShade) / 4;
      _blend(
        corner,
        grid.light[a],
        grid.light[b],
        grid.light[diagonal],
        grid.light[center],
      );
    }
  }

  void _blend(int corner, int a, int b, int c, int center) {
    // A dark solid neighbour would draw a black edge, so it borrows light.
    if ((center >> 4) > 2 || (center & 15) > 2) {
      a = _borrow(a, center);
      b = _borrow(b, center);
      c = _borrow(c, center);
    }
    _cornerSky[corner] = ((a >> 4) + (b >> 4) + (c >> 4) + (center >> 4)) / 4;
    _cornerBlock[corner] = ((a & 15) + (b & 15) + (c & 15) + (center & 15)) / 4;
  }

  static int _borrow(int value, int center) {
    if (value == 0) return center;
    return value >> 4 == 0 ? value | (center & 0xF0) : value;
  }
}

/// Six sides of a cube with one texture place each, in the order of [Face].
List<BlockQuad> cubeQuads(
  List<List<double>> uvs, {
  List<int>? colours,
  int sheet = 0,
  double top = 1,
}) {
  BlockQuad side(Face face, List<double> corners) => BlockQuad(
    corners: corners,
    uvs: _whole(uvs[face.index]),
    face: face,
    cull: top < 1 && face == Face.up ? null : face,
    colour: colours?[face.index] ?? 0xFFFFFFFF,
    sheet: sheet,
  );
  return <BlockQuad>[
    side(Face.down, <double>[0, 0, 1, 1, 0, 1, 1, 0, 0, 0, 0, 0]),
    side(Face.up, <double>[0, top, 0, 1, top, 0, 1, top, 1, 0, top, 1]),
    side(Face.north, <double>[1, top, 0, 0, top, 0, 0, 0, 0, 1, 0, 0]),
    side(Face.south, <double>[0, top, 1, 1, top, 1, 1, 0, 1, 0, 0, 1]),
    side(Face.west, <double>[0, top, 0, 0, top, 1, 0, 0, 1, 0, 0, 0]),
    side(Face.east, <double>[1, top, 1, 1, top, 0, 1, 0, 0, 1, 0, 1]),
  ];
}

/// Corners of the texture rectangle [left, top, right, bottom], clockwise.
List<double> _whole(List<double> r) => <double>[
  r[0], r[1], r[2], r[1], r[2], r[3], r[0], r[3], //
];

/// The box a mesh of [part] can fill.
Bounds3 boundsOf(BlockBox part) => Bounds3(
  Vector3(part.minX.toDouble(), part.minY.toDouble(), part.minZ.toDouble()),
  Vector3(part.maxX.toDouble(), part.maxY.toDouble(), part.maxZ.toDouble()),
);
