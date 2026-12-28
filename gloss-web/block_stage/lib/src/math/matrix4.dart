import 'dart:math' as math;
import 'dart:typed_data';

import 'vector3.dart';

const double degree = math.pi / 180;

/// Column by column, as WebGL takes it.
final class Matrix4 {
  Matrix4._(this.storage);

  factory Matrix4.of(List<double> columns) =>
      Matrix4._(Float64List.fromList(columns));

  factory Matrix4.identity() => Matrix4._(
    Float64List(16)
      ..[0] = 1
      ..[5] = 1
      ..[10] = 1
      ..[15] = 1,
  );

  factory Matrix4.translation(Vector3 by) => Matrix4.identity()
    ..storage[12] = by.x
    ..storage[13] = by.y
    ..storage[14] = by.z;

  factory Matrix4.scale(double x, double y, double z) => Matrix4.identity()
    ..storage[0] = x
    ..storage[5] = y
    ..storage[10] = z;

  factory Matrix4.rotationX(double degrees) {
    final double c = math.cos(degrees * degree), s = math.sin(degrees * degree);
    return Matrix4.identity()
      ..storage[5] = c
      ..storage[6] = s
      ..storage[9] = -s
      ..storage[10] = c;
  }

  factory Matrix4.rotationY(double degrees) {
    final double c = math.cos(degrees * degree), s = math.sin(degrees * degree);
    return Matrix4.identity()
      ..storage[0] = c
      ..storage[2] = -s
      ..storage[8] = s
      ..storage[10] = c;
  }

  factory Matrix4.rotationZ(double degrees) {
    final double c = math.cos(degrees * degree), s = math.sin(degrees * degree);
    return Matrix4.identity()
      ..storage[0] = c
      ..storage[1] = s
      ..storage[4] = -s
      ..storage[5] = c;
  }

  /// Something that looks south in its own space, stood at [position] and
  /// turned to [yaw].
  factory Matrix4.placed(Vector3 position, {double yaw = 0}) =>
      Matrix4.translation(position) * Matrix4.rotationY(-yaw);

  factory Matrix4.perspective({
    required double fovY,
    required double aspect,
    required double near,
    required double far,
    double shiftX = 0,
    double shiftY = 0,
  }) {
    final double f = 1 / math.tan(fovY * degree / 2);
    return Matrix4._(
      Float64List(16)
        ..[0] = f / aspect
        ..[5] = f
        ..[8] = -shiftX
        ..[9] = -shiftY
        ..[10] = (far + near) / (near - far)
        ..[11] = -1
        ..[14] = 2 * far * near / (near - far),
    );
  }

  factory Matrix4.orthographic({
    required double width,
    required double height,
    required double near,
    required double far,
    double shiftX = 0,
    double shiftY = 0,
  }) => Matrix4._(
    Float64List(16)
      ..[0] = 2 / width
      ..[5] = 2 / height
      ..[10] = -2 / (far - near)
      ..[12] = shiftX
      ..[13] = shiftY
      ..[14] = -(far + near) / (far - near)
      ..[15] = 1,
  );

  final Float64List storage;

  Vector3 get translation => Vector3(storage[12], storage[13], storage[14]);
  Vector3 get axisX => Vector3(storage[0], storage[1], storage[2]);
  Vector3 get axisY => Vector3(storage[4], storage[5], storage[6]);
  Vector3 get axisZ => Vector3(storage[8], storage[9], storage[10]);

  Matrix4 operator *(Matrix4 right) {
    final Float64List a = storage, b = right.storage;
    // Each number is read once: this runs for every part of every figure.
    final double a0 = a[0], a1 = a[1], a2 = a[2], a3 = a[3];
    final double a4 = a[4], a5 = a[5], a6 = a[6], a7 = a[7];
    final double a8 = a[8], a9 = a[9], a10 = a[10], a11 = a[11];
    final double a12 = a[12], a13 = a[13], a14 = a[14], a15 = a[15];
    final Float64List out = Float64List(16);
    for (int column = 0; column < 16; column += 4) {
      final double x = b[column], y = b[column + 1];
      final double z = b[column + 2], w = b[column + 3];
      out[column] = a0 * x + a4 * y + a8 * z + a12 * w;
      out[column + 1] = a1 * x + a5 * y + a9 * z + a13 * w;
      out[column + 2] = a2 * x + a6 * y + a10 * z + a14 * w;
      out[column + 3] = a3 * x + a7 * y + a11 * z + a15 * w;
    }
    return Matrix4._(out);
  }

  Vector3 apply(Vector3 p) {
    final Float64List m = storage;
    return Vector3(
      m[0] * p.x + m[4] * p.y + m[8] * p.z + m[12],
      m[1] * p.x + m[5] * p.y + m[9] * p.z + m[13],
      m[2] * p.x + m[6] * p.y + m[10] * p.z + m[14],
    );
  }

  /// Clip coordinates with their w.
  (double, double, double, double) project(Vector3 p) {
    final Float64List m = storage;
    return (
      m[0] * p.x + m[4] * p.y + m[8] * p.z + m[12],
      m[1] * p.x + m[5] * p.y + m[9] * p.z + m[13],
      m[2] * p.x + m[6] * p.y + m[10] * p.z + m[14],
      m[3] * p.x + m[7] * p.y + m[11] * p.z + m[15],
    );
  }

  Bounds3 applyBounds(Bounds3 box) {
    final Vector3 center = apply(box.center);
    final Vector3 half = box.size * 0.5;
    final Float64List m = storage;
    final Vector3 reach = Vector3(
      m[0].abs() * half.x + m[4].abs() * half.y + m[8].abs() * half.z,
      m[1].abs() * half.x + m[5].abs() * half.y + m[9].abs() * half.z,
      m[2].abs() * half.x + m[6].abs() * half.y + m[10].abs() * half.z,
    );
    return Bounds3(center - reach, center + reach);
  }

  /// Null when the matrix flattens space.
  Matrix4? get inverse {
    final Float64List m = storage;
    final double b00 = m[0] * m[5] - m[1] * m[4];
    final double b01 = m[0] * m[6] - m[2] * m[4];
    final double b02 = m[0] * m[7] - m[3] * m[4];
    final double b03 = m[1] * m[6] - m[2] * m[5];
    final double b04 = m[1] * m[7] - m[3] * m[5];
    final double b05 = m[2] * m[7] - m[3] * m[6];
    final double b06 = m[8] * m[13] - m[9] * m[12];
    final double b07 = m[8] * m[14] - m[10] * m[12];
    final double b08 = m[8] * m[15] - m[11] * m[12];
    final double b09 = m[9] * m[14] - m[10] * m[13];
    final double b10 = m[9] * m[15] - m[11] * m[13];
    final double b11 = m[10] * m[15] - m[11] * m[14];
    final double det =
        b00 * b11 - b01 * b10 + b02 * b09 + b03 * b08 - b04 * b07 + b05 * b06;
    if (det.abs() < 1e-18) return null;
    final double d = 1 / det;
    return Matrix4._(
      Float64List(16)
        ..[0] = (m[5] * b11 - m[6] * b10 + m[7] * b09) * d
        ..[1] = (m[2] * b10 - m[1] * b11 - m[3] * b09) * d
        ..[2] = (m[13] * b05 - m[14] * b04 + m[15] * b03) * d
        ..[3] = (m[10] * b04 - m[9] * b05 - m[11] * b03) * d
        ..[4] = (m[6] * b08 - m[4] * b11 - m[7] * b07) * d
        ..[5] = (m[0] * b11 - m[2] * b08 + m[3] * b07) * d
        ..[6] = (m[14] * b02 - m[12] * b05 - m[15] * b01) * d
        ..[7] = (m[8] * b05 - m[10] * b02 + m[11] * b01) * d
        ..[8] = (m[4] * b10 - m[5] * b08 + m[7] * b06) * d
        ..[9] = (m[1] * b08 - m[0] * b10 - m[3] * b06) * d
        ..[10] = (m[12] * b04 - m[13] * b02 + m[15] * b00) * d
        ..[11] = (m[9] * b02 - m[8] * b04 - m[11] * b00) * d
        ..[12] = (m[5] * b07 - m[4] * b09 - m[6] * b06) * d
        ..[13] = (m[0] * b09 - m[1] * b07 + m[2] * b06) * d
        ..[14] = (m[13] * b01 - m[12] * b03 - m[14] * b00) * d
        ..[15] = (m[8] * b03 - m[9] * b01 + m[10] * b00) * d,
    );
  }
}
