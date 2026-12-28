import 'dart:math' as math;

/// A place or a way in the world: +X east, +Y up, +Z south.
final class McVec3 {
  const McVec3(this.x, this.y, this.z);

  static const McVec3 zero = McVec3(0, 0, 0);
  static const McVec3 up = McVec3(0, 1, 0);

  final double x;
  final double y;
  final double z;

  McVec3 operator +(McVec3 o) => McVec3(x + o.x, y + o.y, z + o.z);
  McVec3 operator -(McVec3 o) => McVec3(x - o.x, y - o.y, z - o.z);
  McVec3 operator *(double s) => McVec3(x * s, y * s, z * s);
  McVec3 operator -() => McVec3(-x, -y, -z);

  double dot(McVec3 o) => x * o.x + y * o.y + z * o.z;
  McVec3 cross(McVec3 o) =>
      McVec3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get length => math.sqrt(dot(this));

  /// Unit vector, or [zero] for a (near) zero input.
  McVec3 get normalized {
    final double l = length;
    return l <= 1e-12 ? zero : this * (1 / l);
  }

  List<double> toList() => <double>[x, y, z];

  @override
  bool operator ==(Object other) =>
      other is McVec3 && other.x == x && other.y == y && other.z == z;

  @override
  int get hashCode => Object.hash(x, y, z);

  @override
  String toString() => 'McVec3($x, $y, $z)';
}
