import 'dart:math' as math;

import '../math/matrix4.dart';
import '../math/vector3.dart';

/// Where a picture is taken from.
final class Eye {
  const Eye(
    this.place, {
    this.yaw = 0,
    this.pitch = 0,
    this.roll = 0,
    this.fieldOfView = 70,
    this.near = 0.05,
    this.far = 2600,
    this.shiftX = 0,
    this.shiftY = 0,
  }) : tall = null;

  /// Without perspective: [tall] blocks fit from top to bottom.
  const Eye.flat(
    this.place, {
    required double this.tall,
    this.yaw = 0,
    this.pitch = 0,
    this.near = 0.05,
    this.far = 2600,
    this.shiftX = 0,
    this.shiftY = 0,
  }) : roll = 0,
       fieldOfView = 40;

  /// Looks from [place] at [target].
  factory Eye.towards(
    Vector3 place,
    Vector3 target, {
    double fieldOfView = 70,
  }) {
    final Vector3 way = (target - place).normalized;
    return Eye(
      place,
      yaw: math.atan2(-way.x, way.z) / degree,
      pitch: -math.asin(way.y.clamp(-1, 1)) / degree,
      fieldOfView: fieldOfView,
    );
  }

  final Vector3 place;
  final double yaw;
  final double pitch;
  final double roll;

  /// Degrees from top to bottom.
  final double fieldOfView;

  /// Blocks from top to bottom in a view without perspective.
  final double? tall;

  final double near;
  final double far;

  /// Moves the middle of the view, in halves of the canvas.
  final double shiftX;
  final double shiftY;

  Vector3 get forward {
    final double y = yaw * degree, p = pitch * degree;
    return Vector3(
      -math.sin(y) * math.cos(p),
      -math.sin(p),
      math.cos(y) * math.cos(p),
    );
  }

  Vector3 get right {
    final double y = yaw * degree;
    final Vector3 level = Vector3(-math.cos(y), 0, -math.sin(y));
    if (roll == 0) return level;
    return level * math.cos(roll * degree) +
        level.cross(forward) * math.sin(roll * degree);
  }

  Vector3 get up => right.cross(forward);

  Matrix4 get view => turned * Matrix4.translation(place * -1);

  /// [view] for places given from the eye on.
  Matrix4 get turned {
    final Vector3 r = right, u = up, f = forward;
    return Matrix4.of(<double>[
      r.x, u.x, -f.x, 0, //
      r.y, u.y, -f.y, 0,
      r.z, u.z, -f.z, 0,
      0, 0, 0, 1,
    ]);
  }

  Matrix4 projection(double aspect) {
    final double? tall = this.tall;
    if (tall == null) {
      return Matrix4.perspective(
        fovY: fieldOfView,
        aspect: aspect,
        near: near,
        far: far,
        shiftX: shiftX,
        shiftY: shiftY,
      );
    }
    return Matrix4.orthographic(
      width: tall * aspect,
      height: tall,
      near: near,
      far: far,
      shiftX: shiftX,
      shiftY: shiftY,
    );
  }

  /// Blocks from top to bottom of the picture at a distance.
  double tallAt(double distance) =>
      tall ?? 2 * distance * math.tan(fieldOfView * degree / 2);

  /// Through a place on a canvas of [width] by [height].
  Ray3 rayThrough(double x, double y, double width, double height) {
    final double high = tallAt(1) / 2;
    final double wide = high * width / height;
    final double across = (x / width * 2 - 1 - shiftX) * wide;
    final double down = (1 - y / height * 2 - shiftY) * high;
    if (tall != null) {
      return Ray3(place + right * across + up * down, forward);
    }
    return Ray3(place, (forward + right * across + up * down).normalized);
  }

  @override
  bool operator ==(Object other) =>
      other is Eye &&
      other.place == place &&
      other.yaw == yaw &&
      other.pitch == pitch &&
      other.roll == roll &&
      other.fieldOfView == fieldOfView &&
      other.tall == tall &&
      other.near == near &&
      other.far == far &&
      other.shiftX == shiftX &&
      other.shiftY == shiftY;

  @override
  int get hashCode => Object.hash(place, yaw, pitch, fieldOfView, shiftX);
}

/// Something that moves an [Eye] in real time, whatever the clock of the stage
/// does.
abstract interface class CameraRig {
  Eye get eye;

  /// Nothing is left to glide.
  bool get rests;

  void advance(double seconds);
}

/// The part of a canvas that nothing covers, in the pixels of the page.
final class FreeRoom {
  const FreeRoom(
    this.width,
    this.height, {
    this.left = 0,
    this.top = 0,
    this.right = 0,
    this.bottom = 0,
  });

  final double width;
  final double height;

  /// What is covered at each edge.
  final double left;
  final double top;
  final double right;
  final double bottom;

  double get across => math.max(0.1, (width - left - right) / width);
  double get down => math.max(0.1, (height - top - bottom) / height);
  double get shiftX => (left - right) / width;
  double get shiftY => (bottom - top) / height;
}
