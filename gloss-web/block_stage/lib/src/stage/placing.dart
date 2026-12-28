import 'dart:math' as math;

import '../camera/eye.dart';
import '../ground/ground.dart';
import '../math/matrix4.dart';
import '../math/vector3.dart';
import '../sky/stage_sky.dart';
import '../text/text_layout.dart';
import '../text/text_mesh.dart';
import 'stage.dart';
import 'things.dart';

Matrix4 _facing(
  Vector3 place,
  Billboard billboard,
  double yaw,
  double pitch,
  Eye eye,
) {
  final double toEye = switch (billboard) {
    Billboard.fixed || Billboard.horizontal => yaw,
    Billboard.vertical || Billboard.center => eye.yaw - 180,
  };
  final double tip = switch (billboard) {
    Billboard.fixed || Billboard.vertical => pitch,
    Billboard.horizontal || Billboard.center => -eye.pitch,
  };
  return Matrix4.placed(place, yaw: toEye) * Matrix4.rotationX(tip);
}

/// From the letters of a text into the world, facing the way its billboard says.
Matrix4 placeText(WorldText text, Eye eye) {
  final Matrix4 turned = _facing(
    text.place,
    text.billboard,
    text.yaw,
    text.pitch,
    eye,
  );
  final Matrix4? own = text.transform;
  return own == null ? turned : turned * own;
}

/// Whether the eye is before the quads that lie flat in [matrix].
bool faces(Matrix4 matrix, Eye eye) {
  final Vector3 front = matrix.axisX.cross(matrix.axisY);
  final Vector3 toEye = eye.tall == null
      ? eye.place - matrix.translation
      : eye.forward * -1;
  return front.dot(toEye) > 0;
}

/// From the space of a figure into the world.
Matrix4 placeFigure(Figure figure, Eye eye) {
  final Matrix4 place = figure.place;
  if (figure.billboard == Billboard.fixed) return place;
  final Vector3 front = place.axisZ.normalized;
  return _facing(
        place.translation,
        figure.billboard,
        math.atan2(-front.x, front.z) / degree,
        -math.asin(front.y.clamp(-1, 1)) / degree,
        eye,
      ) *
      Matrix4.scale(place.axisX.length, place.axisY.length, place.axisZ.length);
}

/// Fire turns to the eye about the vertical only.
Matrix4 placeFlames(Figure figure, Eye eye) =>
    _facing(figure.place.translation, Billboard.vertical, 0, 0, eye);

/// The plate of a text in the space of its letters, clockwise from the top left.
List<Vector3> plateCorners(WorldText text, TextLayout layout) {
  final List<double> r = StageSlot.plateOf(layout);
  final double x = StageSlot.originX(text, layout);
  final double y = StageSlot.originY(text, layout);
  Vector3 at(double px, double py) =>
      Vector3((px + x) * fontPixel, (y - py) * fontPixel, 0);
  return <Vector3>[
    at(r[0], r[1]),
    at(r[2], r[1]),
    at(r[2], r[3]),
    at(r[0], r[3]),
  ];
}

Bounds3 boundsOfFigure(Figure figure, Matrix4 place) {
  Bounds3? all;
  for (final FigurePart part in figure.parts) {
    if (part.mesh.isEmpty) continue;
    final Bounds3 one = (place * part.matrix).applyBounds(part.mesh.bounds);
    all = all == null ? one : all.union(one);
  }
  final Bounds3? press = figure.press;
  if (all == null && press != null) return place.applyBounds(press);
  final Vector3 foot = place.translation;
  return all ?? Bounds3(foot, foot);
}

StageLight lightAt(Stage stage, Vector3 place) {
  final Ground? ground = stage.ground;
  return ground == null ? const StageLight(15, 0) : ground.lightAt(place);
}
