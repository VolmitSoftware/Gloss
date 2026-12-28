import 'dart:math' as math;

import '../math/matrix4.dart';
import '../math/spring.dart';
import '../math/vector3.dart';
import 'eye.dart';

/// Turns around a target.
final class OrbitRig implements CameraRig {
  OrbitRig({
    Vector3 target = Vector3.zero,
    double yaw = 180,
    double pitch = 15,
    double distance = 6,
    this.fieldOfView = 45,
    this.closest = 0.5,
    this.furthest = 96,
    this.steepest = 89,
    this.lowest = -89,
    this.floor,
    this.flat = false,
    this.calm = false,
  }) : _x = Spring(target.x),
       _y = Spring(target.y),
       _z = Spring(target.z),
       _yaw = Spring(yaw),
       _pitch = Spring(pitch),
       _zoom = Spring(math.log(distance));

  final double fieldOfView;
  final double closest;
  final double furthest;
  final double steepest;
  final double lowest;

  /// Height the eye never goes below.
  double? floor;

  /// Without perspective, as a drawing from the front, the side or above.
  bool flat;

  /// Arrives at once, for people who asked for less motion.
  bool calm;

  final Spring _x;
  final Spring _y;
  final Spring _z;
  final Spring _yaw;
  final Spring _pitch;

  // The logarithm, so that a step near by and one far off feel the same.
  final Spring _zoom;
  final Spring _shiftX = Spring(0);
  final Spring _shiftY = Spring(0);

  static const double _angle = 0.01, _length = 0.0005, _back = 24;

  double _tallAt(double distance) =>
      2 * distance * math.tan(fieldOfView * degree / 2);

  double get distance => math.exp(_zoom.value);
  Vector3 get target => Vector3(_x.value, _y.value, _z.value);

  /// Where it is going.
  Vector3 get goal => Vector3(_x.goal, _y.goal, _z.goal);
  double get goalYaw => _yaw.goal;
  double get goalPitch => _pitch.goal;
  double get goalDistance => math.exp(_zoom.goal);

  @override
  Eye get eye {
    final double far = distance;
    double pitch = _pitch.value;
    final double? floor = this.floor;
    if (floor != null) {
      final double steep = clampDouble((floor - target.y) / far, -1, 1);
      pitch = math.max(pitch, math.asin(steep) / degree);
    }
    final Eye still = Eye(target, yaw: _yaw.value, pitch: pitch);
    if (flat) {
      // Far back, so that nothing near is cut off.
      return Eye.flat(
        target - still.forward * (far + _back),
        tall: _tallAt(far),
        yaw: _yaw.value,
        pitch: pitch,
        shiftX: _shiftX.value,
        shiftY: _shiftY.value,
      );
    }
    return Eye(
      target - still.forward * far,
      yaw: _yaw.value,
      pitch: pitch,
      fieldOfView: fieldOfView,
      near: clampDouble(far / 100, 0.02, 0.5),
      shiftX: _shiftX.value,
      shiftY: _shiftY.value,
    );
  }

  Iterable<Spring> get _angles => <Spring>[_yaw, _pitch];
  Iterable<Spring> get _lengths => <Spring>[
    _x,
    _y,
    _z,
    _zoom,
    _shiftX,
    _shiftY,
  ];

  @override
  bool get rests =>
      _angles.every((Spring s) => s.rests(_angle)) &&
      _lengths.every((Spring s) => s.rests(_length));

  @override
  void advance(double seconds) {
    if (calm) {
      arrive();
      return;
    }
    for (final Spring spring in _angles) {
      spring.advance(seconds, _angle);
    }
    for (final Spring spring in _lengths) {
      spring.advance(seconds, _length);
    }
  }

  void arrive() {
    for (final Spring spring in _angles.followedBy(_lengths)) {
      spring.jump(spring.goal);
    }
  }

  void turnBy(double yaw, double pitch) {
    _yaw.goal += yaw;
    _pitch.goal = clampDouble(_pitch.goal + pitch, lowest, steepest);
  }

  void zoomBy(double factor) => _zoom.goal = math.log(
    clampDouble(goalDistance * factor, closest, furthest),
  );

  /// Moves the target with the pointer, in parts of the height of the canvas.
  void slideBy(double across, double down) {
    final Eye still = Eye(goal, yaw: _yaw.goal, pitch: _pitch.goal);
    final double tall = _tallAt(goalDistance);
    _aim(goal - still.right * (across * tall) + still.up * (down * tall));
  }

  void _aim(Vector3 to) {
    _x.goal = to.x;
    _y.goal = to.y;
    _z.goal = to.z;
  }

  /// Goes there by the shorter way round.
  void flyTo({Vector3? target, double? yaw, double? pitch, double? distance}) {
    if (target != null) _aim(target);
    if (yaw != null) {
      final double turn = (yaw - _yaw.goal + 540) % 360 - 180;
      _yaw.goal += turn;
    }
    if (pitch != null) _pitch.goal = clampDouble(pitch, lowest, steepest);
    if (distance != null) {
      _zoom.goal = math.log(clampDouble(distance, closest, furthest));
    }
  }

  /// Goes along with something that walks, without gliding after it.
  void carry(Vector3 by) {
    _x.shift(by.x);
    _y.shift(by.y);
    _z.shift(by.z);
  }

  /// Puts [subject] whole into the middle of what is free of the canvas.
  void frame(Bounds3 subject, FreeRoom room, {double air = 1.15}) =>
      framePoints(subject.corners, room, air: air);

  /// The same for a shape that does not fill its box.
  void framePoints(
    Iterable<Vector3> points,
    FreeRoom room, {
    double air = 1.15,
  }) {
    final Eye still = Eye(Vector3.zero, yaw: _yaw.goal, pitch: _pitch.goal);
    final Vector3 right = still.right, up = still.up, forward = still.forward;
    final List<(double, double, double)> seen = <(double, double, double)>[
      for (final Vector3 p in points) (p.dot(right), p.dot(up), p.dot(forward)),
    ];
    if (seen.isEmpty) return;
    final double tall = math.tan(fieldOfView * degree / 2) * room.down / air;
    final double wide =
        math.tan(fieldOfView * degree / 2) *
        room.width /
        room.height *
        room.across /
        air;
    double near = double.infinity, far = double.negativeInfinity;
    for (final (_, _, double depth) in seen) {
      near = math.min(near, depth);
      far = math.max(far, depth);
    }
    final double middle = (near + far) / 2;
    // A flat view shows the same whatever the depth.
    double depthOf(double depth) => flat ? 0 : depth - middle;
    double away = closest;
    (double, double) span(double slope, double Function(int) along) {
      double low = double.infinity, high = double.negativeInfinity;
      for (int i = 0; i < seen.length; i++) {
        final double lean = slope * depthOf(seen[i].$3);
        high = math.max(high, along(i) - lean);
        low = math.min(low, along(i) + lean);
      }
      return (low, high);
    }

    final (double left, double most) = span(wide, (int i) => seen[i].$1);
    final (double low, double top) = span(tall, (int i) => seen[i].$2);
    away = math.max(away, (most - left) / 2 / wide);
    away = math.max(away, (top - low) / 2 / tall);
    away = clampDouble(away, closest, furthest);
    double centred(double from, double to, double Function(int) along) {
      double at = (from + to) / 2;
      // The side with room to spare has its middle elsewhere.
      for (int round = 0; round < 6; round++) {
        double least = double.infinity, most = double.negativeInfinity;
        for (int i = 0; i < seen.length; i++) {
          final double part =
              (along(i) - at) / math.max(0.05, away + depthOf(seen[i].$3));
          least = math.min(least, part);
          most = math.max(most, part);
        }
        at += (least + most) / 2 * away;
      }
      return at;
    }

    _aim(
      right * centred(left, most, (int i) => seen[i].$1) +
          up * centred(low, top, (int i) => seen[i].$2) +
          forward * middle,
    );
    _zoom.goal = math.log(away);
    _shiftX.goal = room.shiftX;
    _shiftY.goal = room.shiftY;
  }
}
