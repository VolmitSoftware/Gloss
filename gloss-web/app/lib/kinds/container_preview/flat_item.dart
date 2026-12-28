import 'dart:math' as math;
import 'dart:typed_data';

import 'package:block_stage/block_stage.dart';

import '../../stage/brush.dart';
import '../../stage/stage_pictures.dart';

/// One face of a figure as somebody sees it who stands right before it.
typedef _Face = ({
  double left,
  double top,
  double width,
  double height,
  double u,
  double v,
  double uWide,
  double vHigh,
  double depth,
  String texture,
});

/// Draws the faces of [parts] that look at the reader, without any
/// perspective. ([x], [y]) is the middle and [size] one block, in pixels.
/// False while a texture is on its way.
///
/// It is for things that stand straight, such as the items of a card: a face
/// that is turned is drawn as wide as it looks.
bool paintFlat(
  Brush brush,
  StagePictures pictures,
  List<FigurePart> parts, {
  required String Function(String texture) addressOf,
  required double x,
  required double y,
  required double size,
}) {
  final List<_Face> faces = <_Face>[
    for (final FigurePart part in parts) ..._facesOf(part),
  ]..sort((_Face a, _Face b) => a.depth.compareTo(b.depth));
  bool isWhole = true;
  for (final _Face face in faces) {
    final StagePicture? picture = pictures.of(addressOf(face.texture));
    if (picture == null) {
      isWhole = false;
      continue;
    }
    final double width = face.width * size, height = face.height * size;
    brush
      ..save()
      ..smoothing = false
      ..translate(
        x + (face.left + face.width / 2) * size,
        y + (face.top + face.height / 2) * size,
      )
      ..scale(face.uWide.sign, face.vHigh.sign)
      ..image(
        picture,
        -width / 2,
        -height / 2,
        width,
        height,
        part: (
          x: face.u * picture.width,
          y: face.v * picture.height,
          width: face.uWide.abs() * picture.width,
          height: face.vHigh.abs() * picture.height,
        ),
      )
      ..restore();
  }
  return isWhole;
}

Iterable<_Face> _facesOf(FigurePart part) sync* {
  final Mesh mesh = part.mesh;
  final Float32List floats = Float32List.sublistView(mesh.vertices);
  for (int quad = 0; quad < mesh.quadCount; quad++) {
    final List<Vector3> at = <Vector3>[
      for (int i = 0; i < 4; i++) part.matrix.apply(mesh.corner(quad, i)),
    ];
    final Vector3 out = (at[1] - at[0]).cross(at[2] - at[0]);
    if (out.z.abs() < 1e-6 || out.z > 0) continue;
    (double, double) uv(int i) {
      final int from = (quad * 4 + i) * (Mesh.stride ~/ 4) + 3;
      return (floats[from], floats[from + 1]);
    }

    final double left = at.map((Vector3 p) => p.x).reduce(math.min);
    final double right = at.map((Vector3 p) => p.x).reduce(math.max);
    final double top = at.map((Vector3 p) => p.y).reduce(math.max);
    final double bottom = at.map((Vector3 p) => p.y).reduce(math.min);
    int cornerAt(double x, double y) {
      int best = 0;
      double least = double.infinity;
      for (int i = 0; i < 4; i++) {
        final double far = (at[i].x - x).abs() + (at[i].y - y).abs();
        if (far < least) (best, least) = (i, far);
      }
      return best;
    }

    final (double u0, double v0) = uv(cornerAt(left, top));
    final (double u1, double v1) = uv(cornerAt(right, bottom));
    if (u0 == u1 || v0 == v1) continue;
    yield (
      left: left,
      top: -top,
      width: right - left,
      height: top - bottom,
      u: math.min(u0, u1),
      v: math.min(v0, v1),
      uWide: u1 - u0,
      vHigh: v1 - v0,
      depth: at.fold<double>(0, (double sum, Vector3 p) => sum + p.z / 4),
      texture: part.texture,
    );
  }
}
