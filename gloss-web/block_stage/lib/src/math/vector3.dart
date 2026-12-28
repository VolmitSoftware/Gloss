import 'dart:math' as math;

final class Vector3 {
  const Vector3(this.x, this.y, this.z);

  static const Vector3 zero = Vector3(0, 0, 0);
  static const Vector3 up = Vector3(0, 1, 0);

  final double x;
  final double y;
  final double z;

  Vector3 operator +(Vector3 other) =>
      Vector3(x + other.x, y + other.y, z + other.z);
  Vector3 operator -(Vector3 other) =>
      Vector3(x - other.x, y - other.y, z - other.z);
  Vector3 operator *(double factor) =>
      Vector3(x * factor, y * factor, z * factor);
  Vector3 operator -() => Vector3(-x, -y, -z);

  double dot(Vector3 other) => x * other.x + y * other.y + z * other.z;

  Vector3 cross(Vector3 other) => Vector3(
    y * other.z - z * other.y,
    z * other.x - x * other.z,
    x * other.y - y * other.x,
  );

  double get length => math.sqrt(dot(this));

  Vector3 get normalized {
    final double size = length;
    return size == 0 ? zero : this * (1 / size);
  }

  double distanceTo(Vector3 other) => (this - other).length;

  Vector3 lerp(Vector3 to, double t) => this + (to - this) * t;

  @override
  bool operator ==(Object other) =>
      other is Vector3 && other.x == x && other.y == y && other.z == z;

  @override
  int get hashCode => Object.hash(x, y, z);

  @override
  String toString() => '($x, $y, $z)';
}

/// A box with its sides along the axes.
final class Bounds3 {
  const Bounds3(this.min, this.max);

  factory Bounds3.around(Iterable<Vector3> points) {
    double minX = double.infinity, minY = double.infinity;
    double minZ = double.infinity, maxX = double.negativeInfinity;
    double maxY = double.negativeInfinity, maxZ = double.negativeInfinity;
    for (final Vector3 point in points) {
      minX = math.min(minX, point.x);
      minY = math.min(minY, point.y);
      minZ = math.min(minZ, point.z);
      maxX = math.max(maxX, point.x);
      maxY = math.max(maxY, point.y);
      maxZ = math.max(maxZ, point.z);
    }
    return Bounds3(Vector3(minX, minY, minZ), Vector3(maxX, maxY, maxZ));
  }

  final Vector3 min;
  final Vector3 max;

  Vector3 get center => (min + max) * 0.5;
  Vector3 get size => max - min;
  double get radius => size.length / 2;

  Bounds3 union(Bounds3 other) =>
      Bounds3.around(<Vector3>[min, max, other.min, other.max]);

  Iterable<Vector3> get corners sync* {
    for (int i = 0; i < 8; i++) {
      yield Vector3(
        i & 1 == 0 ? min.x : max.x,
        i & 2 == 0 ? min.y : max.y,
        i & 4 == 0 ? min.z : max.z,
      );
    }
  }

  bool overlaps(Bounds3 other) =>
      min.x < other.max.x &&
      max.x > other.min.x &&
      min.y < other.max.y &&
      max.y > other.min.y &&
      min.z < other.max.z &&
      max.z > other.min.z;
}

final class Ray3 {
  const Ray3(this.origin, this.direction);

  final Vector3 origin;

  /// Length 1.
  final Vector3 direction;

  Vector3 at(double distance) => origin + direction * distance;

  /// Distance to the front of [box], 0 from inside, null when it misses.
  double? meets(Bounds3 box) {
    double near = 0;
    double far = double.infinity;
    for (int axis = 0; axis < 3; axis++) {
      final double from = _axis(origin, axis);
      final double step = _axis(direction, axis);
      final double low = _axis(box.min, axis);
      final double high = _axis(box.max, axis);
      if (step.abs() < 1e-12) {
        if (from < low || from > high) return null;
        continue;
      }
      final double a = (low - from) / step;
      final double b = (high - from) / step;
      near = math.max(near, math.min(a, b));
      far = math.min(far, math.max(a, b));
      if (near > far) return null;
    }
    return near;
  }

  /// Distance to a triangle seen from either side.
  double? meetsTriangle(Vector3 a, Vector3 b, Vector3 c) {
    final Vector3 ab = b - a;
    final Vector3 ac = c - a;
    final Vector3 p = direction.cross(ac);
    final double det = ab.dot(p);
    if (det.abs() < 1e-12) return null;
    final Vector3 s = origin - a;
    final double u = s.dot(p) / det;
    if (u < 0 || u > 1) return null;
    final Vector3 q = s.cross(ab);
    final double v = direction.dot(q) / det;
    if (v < 0 || u + v > 1) return null;
    final double distance = ac.dot(q) / det;
    return distance >= 0 ? distance : null;
  }
}

double _axis(Vector3 vector, int axis) => switch (axis) {
  0 => vector.x,
  1 => vector.y,
  _ => vector.z,
};
