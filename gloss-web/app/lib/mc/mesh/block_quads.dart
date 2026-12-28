/// Elements of a block model as quads, the way the client bakes them.
///
/// Corners go top left, top right, bottom right, bottom left as seen from
/// outside, clockwise. The client walks the same four the other way round,
/// which is why a face's `rotation` shifts its texture places backwards here.
library;

import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../assets/mc_model_json.dart';
import '../assets/mc_model_resolver.dart';
import '../assets/mc_uv.dart';

/// [turns] are quarters about the vertical, north to east to south.
List<BlockQuad> mcBlockQuads(
  McResolvedModel model, {
  required McUvLookup uv,
  required McTintLookup tint,
  int turns = 0,
  int sheet = 0,
}) {
  final List<BlockQuad> quads = <BlockQuad>[];
  for (final (int at, McResolvedElement element) in model.elements.indexed) {
    final int layer = model.elements
        .take(at)
        .where((McResolvedElement other) => _sameBox(other, element))
        .length;
    for (final MapEntry<String, McResolvedFace> side in element.faces.entries) {
      final McResolvedFace face = side.value;
      quads.add(
        BlockQuad(
          corners: _turned(
            _leaning(_corners(side.key, element), element.rotation),
            turns,
          ),
          uvs: _places(uv(face.texture) ?? McUvRect.missing, face),
          face: _turnedFace(
            Face.values.byName(element.shadedAs ?? side.key),
            turns,
          ),
          cull: face.cullface == null
              ? null
              : _turnedFace(Face.values.byName(face.cullface!), turns),
          colour: tint(face.tintIndex),
          sheet: sheet,
          layer: layer,
          shaded: element.shadedAs != 'up',
          smooth: model.smooth,
        ),
      );
    }
  }
  return quads;
}

/// The same quads around the middle of the block, for a display or a drop.
Mesh mcBlockMesh(List<BlockQuad> quads) {
  final MeshBuilder builder = MeshBuilder(quads: math.max(1, quads.length));
  for (final BlockQuad quad in quads) {
    builder.quad(
      quad.corners,
      quad.uvs,
      colour: quad.colour,
      layer: quad.layer,
      normal: quad.shaded ? null : Vector3.up,
      offsetX: -0.5,
      offsetY: -0.5,
      offsetZ: -0.5,
    );
  }
  return builder.build();
}

bool _sameBox(McResolvedElement a, McResolvedElement b) {
  for (int i = 0; i < 3; i++) {
    if (a.from[i] != b.from[i] || a.to[i] != b.to[i]) return false;
  }
  return true;
}

List<double> _corners(String face, McResolvedElement element) {
  final double x0 = element.from[0] / 16, x1 = element.to[0] / 16;
  final double y0 = element.from[1] / 16, y1 = element.to[1] / 16;
  final double z0 = element.from[2] / 16, z1 = element.to[2] / 16;
  return switch (face) {
    'up' => <double>[x0, y1, z0, x1, y1, z0, x1, y1, z1, x0, y1, z1],
    'down' => <double>[x0, y0, z1, x1, y0, z1, x1, y0, z0, x0, y0, z0],
    'north' => <double>[x1, y1, z0, x0, y1, z0, x0, y0, z0, x1, y0, z0],
    'south' => <double>[x0, y1, z1, x1, y1, z1, x1, y0, z1, x0, y0, z1],
    'west' => <double>[x0, y1, z0, x0, y1, z1, x0, y0, z1, x0, y0, z0],
    'east' => <double>[x1, y1, z1, x1, y1, z0, x1, y0, z0, x1, y0, z1],
    _ => throw ArgumentError.value(face, 'face'),
  };
}

List<double> _places(McUvRect tile, McResolvedFace face) {
  final double u0 = tile.u(face.uv[0] / 16), v0 = tile.v(face.uv[1] / 16);
  final double u1 = tile.u(face.uv[2] / 16), v1 = tile.v(face.uv[3] / 16);
  final List<double> places = <double>[u0, v0, u1, v0, u1, v1, u0, v1];
  final int shift = face.rotation ~/ 90 % 4 * 2;
  return <double>[for (int i = 0; i < 8; i++) places[(i - shift + 8) % 8]];
}

/// A turn about one axis can stretch the other two, so that a cross still
/// reaches the edges of its block.
List<double> _leaning(List<double> corners, McRotationJson? turn) {
  if (turn == null) return corners;
  final List<double> out = List<double>.of(corners);
  for (final (int axis, double angle) in <double>[
    turn.x,
    turn.y,
    turn.z,
  ].indexed) {
    if (angle == 0) continue;
    final int p = (axis + 1) % 3, q = (axis + 2) % 3;
    final double op = turn.origin[p] / 16, oq = turn.origin[q] / 16;
    final double c = math.cos(angle * degree), s = math.sin(angle * degree);
    final double grow = turn.rescale ? 1 / c.abs() : 1;
    for (int i = 0; i < 12; i += 3) {
      final double a = (out[i + p] - op) * grow, b = (out[i + q] - oq) * grow;
      out[i + p] = op + a * c - b * s;
      out[i + q] = oq + a * s + b * c;
    }
  }
  return out;
}

List<double> _turned(List<double> corners, int turns) {
  List<double> out = corners;
  for (int turn = 0; turn < turns % 4; turn++) {
    out = <double>[
      for (int i = 0; i < 12; i += 3) ...<double>[
        1 - out[i + 2],
        out[i + 1],
        out[i],
      ],
    ];
  }
  return out;
}

const List<Face> _round = <Face>[Face.north, Face.east, Face.south, Face.west];

Face _turnedFace(Face face, int turns) {
  final int at = _round.indexOf(face);
  return at < 0 ? face : _round[(at + turns) % 4];
}
