import 'dart:math' as math;
import 'dart:typed_data';

import '../math/vector3.dart';
import '../sky/stage_sky.dart';

/// Quads as the painter takes them. A mesh does not change; hand over the same
/// one again and it stays on the graphics card.
final class Mesh {
  Mesh._(this.vertices, this.bounds)
    : _floats = Float32List.sublistView(vertices);

  /// Bytes of one corner: place, texture place, texture limits, normal and
  /// shade, colour, light, layer and part.
  static const int stride = 40;

  final Uint8List vertices;
  final Bounds3 bounds;
  final Float32List _floats;

  int get quadCount => vertices.length ~/ (stride * 4);
  bool get isEmpty => vertices.isEmpty;

  Vector3 corner(int quad, int index) {
    final int at = (quad * 4 + index) * (stride ~/ 4);
    return Vector3(_floats[at], _floats[at + 1], _floats[at + 2]);
  }

  /// Distance along [ray], given in the space of the mesh.
  double? meets(Ray3 ray) {
    if (ray.meets(bounds) == null) return null;
    double? nearest;
    for (int quad = 0; quad < quadCount; quad++) {
      final Vector3 a = corner(quad, 0), c = corner(quad, 2);
      final double? hit =
          ray.meetsTriangle(a, corner(quad, 1), c) ??
          ray.meetsTriangle(a, c, corner(quad, 3));
      if (hit != null && (nearest == null || hit < nearest)) nearest = hit;
    }
    return nearest;
  }
}

/// Collects quads whose corners go clockwise as seen from outside.
final class MeshBuilder {
  MeshBuilder({int quads = 32}) {
    _bytes = Uint8List(quads * 4 * Mesh.stride);
    _data = ByteData.sublistView(_bytes);
  }

  late Uint8List _bytes;
  late ByteData _data;
  int _length = 0;
  double _minX = double.infinity, _minY = double.infinity;
  double _minZ = double.infinity, _maxX = double.negativeInfinity;
  double _maxY = double.negativeInfinity, _maxZ = double.negativeInfinity;

  bool get isEmpty => _length == 0;

  /// [corners] are four places, [uvs] four texture places from 0 to 1.
  ///
  /// [shades], [skies] and [blocks] hold a value per corner where they differ.
  /// [layer] lifts a quad off another one in the same plane.
  void quad(
    List<double> corners,
    List<double> uvs, {
    int colour = 0xFFFFFFFF,
    double shade = 1,
    StageLight light = StageLight.full,
    int layer = 0,
    Vector3? normal,
    List<double>? shades,
    List<double>? skies,
    List<double>? blocks,
    double offsetX = 0,
    double offsetY = 0,
    double offsetZ = 0,
  }) {
    _reserve();
    final Vector3 out = normal ?? _outside(corners);
    final double minU = math.min(uvs[0], math.min(uvs[2], uvs[4]));
    final double maxU = math.max(uvs[0], math.max(uvs[2], uvs[4]));
    final double minV = math.min(uvs[1], math.min(uvs[3], uvs[5]));
    final double maxV = math.max(uvs[1], math.max(uvs[3], uvs[5]));
    for (int i = 0; i < 4; i++) {
      final int at = _length;
      final double x = corners[i * 3] + offsetX;
      final double y = corners[i * 3 + 1] + offsetY;
      final double z = corners[i * 3 + 2] + offsetZ;
      _data
        ..setFloat32(at, x, Endian.host)
        ..setFloat32(at + 4, y, Endian.host)
        ..setFloat32(at + 8, z, Endian.host)
        ..setFloat32(at + 12, uvs[i * 2], Endian.host)
        ..setFloat32(at + 16, uvs[i * 2 + 1], Endian.host)
        ..setUint16(at + 20, _unit16(minU), Endian.host)
        ..setUint16(at + 22, _unit16(minV), Endian.host)
        ..setUint16(at + 24, _unit16(maxU), Endian.host)
        ..setUint16(at + 26, _unit16(maxV), Endian.host)
        ..setInt8(at + 28, (out.x * 127).round())
        ..setInt8(at + 29, (out.y * 127).round())
        ..setInt8(at + 30, (out.z * 127).round())
        ..setUint8(at + 31, _unit8(shades?[i] ?? shade))
        ..setUint8(at + 32, (colour >> 16) & 0xFF)
        ..setUint8(at + 33, (colour >> 8) & 0xFF)
        ..setUint8(at + 34, colour & 0xFF)
        ..setUint8(at + 35, (colour >> 24) & 0xFF)
        ..setUint8(at + 36, ((skies?[i] ?? light.sky) * 16).round())
        ..setUint8(at + 37, ((blocks?[i] ?? light.block) * 16).round())
        ..setUint8(at + 38, layer)
        ..setUint8(at + 39, 0);
      _length += Mesh.stride;
      if (x < _minX) _minX = x;
      if (y < _minY) _minY = y;
      if (z < _minZ) _minZ = z;
      if (x > _maxX) _maxX = x;
      if (y > _maxY) _maxY = y;
      if (z > _maxZ) _maxZ = z;
    }
  }

  Mesh build() => Mesh._(
    _bytes.sublist(0, _length),
    isEmpty
        ? const Bounds3(Vector3.zero, Vector3.zero)
        : Bounds3(Vector3(_minX, _minY, _minZ), Vector3(_maxX, _maxY, _maxZ)),
  );

  void _reserve() {
    if (_length + Mesh.stride * 4 <= _bytes.length) return;
    final Uint8List grown = Uint8List(_bytes.length * 2);
    grown.setRange(0, _length, _bytes);
    _bytes = grown;
    _data = ByteData.sublistView(grown);
  }

  static Vector3 _outside(List<double> c) {
    // Through the diagonals, so a quad with two equal corners has one too.
    final Vector3 across = Vector3(c[6] - c[0], c[7] - c[1], c[8] - c[2]);
    final Vector3 other = Vector3(c[9] - c[3], c[10] - c[4], c[11] - c[5]);
    return other.cross(across).normalized;
  }

  static int _unit16(double value) =>
      (value * 65535).round().clamp(0, 65535).toInt();
  static int _unit8(double value) =>
      (value * 255).round().clamp(0, 255).toInt();
}
