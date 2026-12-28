import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../model/hui_component.dart' show HuiHoverEasing;
import '../model/hui_menu.dart' show huiMaxDistanceCeiling;
import '../model/vec3.dart';

/// Where an open menu hangs in the world (`MenuTransform`).
///
/// A menu has its own directions: x to the right hand of its viewer, y up and
/// z away from him. [turned] and [at] bring those into the world.
final class MenuPlace {
  MenuPlace(
    this.feet, {
    this.offset = Vector3.zero,
    this.yaw = 180,
    this.pitch = 0,
    this.roll = 0,
    this.scale = 1,
  });

  /// The menu of a document, for a player whose feet are at [feet] and who
  /// looks to [yaw].
  factory MenuPlace.of(
    Vec3 offset,
    Vector3 feet, {
    double yaw = 180,
    double pitch = 0,
    double roll = 0,
    double scale = 1,
  }) => MenuPlace(
    feet,
    offset: Vector3(offset.x, offset.y, offset.z),
    yaw: yaw,
    pitch: pitch,
    roll: roll,
    scale: scale,
  );

  /// Of the player who opened it, or the place of a panel.
  final Vector3 feet;

  /// To the middle of the menu, in its own directions. [scale] does not count
  /// for it.
  final Vector3 offset;
  final double yaw, pitch, roll, scale;

  /// How its displays are turned.
  double get displayYaw => yaw + 180;
  double get displayPitch => -pitch;
  double get displayRoll => -roll;

  late final Matrix4 turn =
      Matrix4.rotationY(-displayYaw) *
      Matrix4.rotationX(displayPitch) *
      Matrix4.rotationZ(displayRoll);

  /// A direction of the menu in the world.
  Vector3 turned(double x, double y, double z) =>
      turn.axisX * x + turn.axisY * y - turn.axisZ * z;

  /// A place of the menu, counted from [feet] as the offsets of the canvas are.
  Vector3 at(double x, double y, double z) => feet + turned(x, y, z);

  Vector3 get origin => at(offset.x, offset.y, offset.z);

  /// The plane that a box of the menu around [center] lies in.
  MenuPlane plane(Vector3 center) =>
      MenuPlane(center, right: turned(1, 0, 0), up: turned(0, 1, 0));

  MenuPlace moved(Vector3 feet, double yaw) => MenuPlace(
    feet,
    offset: offset,
    yaw: yaw,
    pitch: pitch,
    roll: roll,
    scale: scale,
  );
}

/// The plane of an icon or of its press box (`CollisionPlane`).
final class MenuPlane {
  MenuPlane(this.center, {required this.right, required this.up});

  final Vector3 center;

  /// The right hand of the one who looks at its front.
  final Vector3 right;
  final Vector3 up;

  /// Out of its front.
  late final Vector3 normal = right.cross(up).normalized;

  static const Vector3 _up = Vector3(0, 1, 0);

  /// Turned to the eyes at [viewer] as its billboard says
  /// (`MenuIcon.orientPlane`).
  MenuPlane towards(Vector3 viewer, String billboard) {
    final Vector3 to = viewer - center;
    if (to.dot(to) < 1e-12) return this;
    switch (billboard) {
      case 'vertical':
        final Vector3 flat = Vector3(to.x, 0, to.z);
        if (flat.dot(flat) < 1e-12) return this;
        return MenuPlane(
          center,
          right: _up.cross(flat.normalized).normalized,
          up: _up,
        );
      case 'horizontal':
        final Vector3 axis = right.normalized;
        final Vector3 out = to - axis * to.dot(axis);
        if (out.dot(out) < 1e-12) return this;
        return MenuPlane(
          center,
          right: axis,
          up: out.normalized.cross(axis).normalized,
        );
      case 'center':
        final Vector3 out = to.normalized;
        final Vector3 across = (out.y.abs() > .999 ? up : _up).cross(out);
        if (across.dot(across) < 1e-12) return this;
        final Vector3 axis = across.normalized;
        return MenuPlane(center, right: axis, up: out.cross(axis).normalized);
    }
    return this;
  }

  /// How far along [ray] it is met, null for a miss. Both sides count, the
  /// edges do not (`CollisionPlane.isLookingAt`).
  double? hit(Ray3 ray, double width, double height) {
    final double way = normal.dot(ray.direction);
    if (way.abs() < 1e-9) return null;
    final double distance = normal.dot(center - ray.origin) / way;
    if (distance < 0) return null;
    final Vector3 from = ray.at(distance) - center;
    return right.dot(from).abs() < width / 2 && up.dot(from).abs() < height / 2
        ? distance
        : null;
  }

  List<Vector3> corners(double width, double height) => <Vector3>[
    for (final (double x, double y) in const <(double, double)>[
      (-.5, -.5),
      (.5, -.5),
      (.5, .5),
      (-.5, .5),
    ])
      center + right * (x * width) + up * (y * height),
  ];
}

/// Whether a menu stays open for a player at [distance] from its middle. Its
/// own offset is free (`MenuSession.isWithinMaxDistance`).
bool menuStaysOpen(double distance, double? maxDistance, Vector3 offset) =>
    distance * distance <= _reachSquared(maxDistance, offset);

/// How far from its middle a player may go before the menu closes.
double menuReach(double? maxDistance, Vector3 offset) =>
    math.sqrt(_reachSquared(maxDistance, offset));

double _reachSquared(double? maxDistance, Vector3 offset) {
  final double most = (maxDistance ?? huiMaxDistanceCeiling)
      .clamp(0, huiMaxDistanceCeiling)
      .toDouble();
  return most * most + offset.dot(offset);
}

/// How long a component has been looked at, one tick later. It leans back as
/// slowly as it came.
int hoverAfter(int ticks, int duration, {required bool looked}) => looked
    ? math.min(ticks + 1, math.max(1, duration))
    : math.max(0, duration == 0 ? 0 : ticks - 1);

/// The part of the whole way that [ticks] of [duration] have brought it.
double hoverShare(int ticks, int duration, HuiHoverEasing easing) =>
    hoverEasing(duration == 0 ? ticks.toDouble() : ticks / duration, easing);

double hoverEasing(double progress, HuiHoverEasing easing) {
  final double value = progress.clamp(0, 1);
  switch (easing) {
    case HuiHoverEasing.linear:
      return value;
    case HuiHoverEasing.easeOutCubic:
      final double inverse = 1 - value;
      return 1 - inverse * inverse * inverse;
    case HuiHoverEasing.easeInOutCubic:
      if (value < 0.5) return 4 * value * value * value;
      final double inverse = -2 * value + 2;
      return 1 - inverse * inverse * inverse / 2;
    case HuiHoverEasing.backOut:
      final double shifted = value - 1;
      return 1 +
          2.70158 * shifted * shifted * shifted +
          1.70158 * shifted * shifted;
  }
}
