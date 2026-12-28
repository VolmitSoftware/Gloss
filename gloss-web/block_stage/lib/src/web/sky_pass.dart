import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../camera/eye.dart';
import '../ground/ground.dart';
import '../image/tile_image.dart';
import '../math/matrix4.dart';
import '../math/seeded.dart';
import '../math/vector3.dart';
import '../sky/stage_sky.dart';
import 'gl.dart';
import 'shaders/sky_shader.dart';
import 'shot.dart';

/// Sky, sun, moon, stars, clouds and the land up to the horizon.
final class SkyPass {
  SkyPass(this._gl)
    : _dome = Program(_gl, skyVertex, skyFragment),
      _discs = Program(_gl, discVertex, discFragment),
      _clouds = Program(_gl, cloudVertex, cloudFragment),
      _plain = Program(_gl, plainVertex, plainFragment),
      _empty = _gl.createVertexArray()!;

  final Gl _gl;
  final Program _dome;
  final Program _discs;
  final Program _clouds;
  final Program _plain;
  final web.WebGLVertexArrayObject _empty;

  /// The programs of every picture outdoors, and those of a whole one.
  Iterable<Program> get first => <Program>[_dome, _plain];
  Iterable<Program> get later => <Program>[_discs, _clouds];

  /// Whether clouds, sun, moon and stars would not hold up the page.
  bool get ready => later.every((Program program) => program.ready);

  static const int _stars = 1500;
  static const double _cell = 12;
  static const int _band = 64;

  web.WebGLVertexArrayObject? _discArray;
  int _starCorners = 0;
  web.WebGLVertexArrayObject? _cloudArray;
  final List<_CloudField> _fields = <_CloudField>[];
  TileImage? _cloudImage;
  web.WebGLVertexArrayObject? _landArray;
  web.WebGLBuffer? _landBuffer;

  void drawLand(Shot shot, GroundPlain plain, Ground ground, double end) {
    _plain.use();
    if (!shot.textures.bind(_plain, plain.texture, shot.time)) return;
    if (_landArray == null) {
      _landArray = _gl.createVertexArray();
      _landBuffer = _gl.createBuffer();
      _gl
        ..bindVertexArray(_landArray)
        ..bindBuffer(Gl.ARRAY_BUFFER, _landBuffer)
        ..fields(const <Field>[Field(0, 3, Gl.FLOAT, 0)], 12);
    }
    final Vector3 eye = shot.eye;
    final double x0 = ground.box.minX - eye.x, x1 = ground.box.maxX - eye.x;
    final double z0 = ground.box.minZ - eye.z, z1 = ground.box.maxZ - eye.z;
    final double far = end + 16, y = plain.y - eye.y;
    final List<double> corners = <double>[];
    void strip(double ax, double az, double bx, double bz) {
      final double l = math.max(ax, -far), r = math.min(bx, far);
      final double t = math.max(az, -far), b = math.min(bz, far);
      if (l >= r || t >= b) return;
      corners
        ..addAll(<double>[l, y, t, l, y, b, r, y, b])
        ..addAll(<double>[l, y, t, r, y, b, r, y, t]);
    }

    strip(-far, -far, far, z0);
    strip(-far, z1, far, far);
    strip(-far, z0, x0, z1);
    strip(x1, z0, far, z1);
    final int land = corners.length ~/ 3;
    corners.addAll(_earth(shot, y));
    if (corners.isEmpty) return;
    shot
      ..giveView(_plain)
      ..giveAir(_plain);
    final (double r, double g, double b) = shot.frame.lights.colourOf(
      const StageLight(15, 0),
    );
    final int tint = plain.tint;
    _plain
      ..image('uImage', 0)
      ..triple('uFrom', eye.x, eye.y, eye.z)
      ..four(
        'uTile',
        plain.tile[0],
        plain.tile[1],
        plain.tile[2],
        plain.tile[3],
      )
      ..four(
        'uTint',
        ((tint >> 16) & 0xFF) / 255 * r,
        ((tint >> 8) & 0xFF) / 255 * g,
        (tint & 0xFF) / 255 * b,
        1,
      )
      ..number('uTurned', plain.turned ? 1 : 0)
      ..number('uEarth', 0);
    _gl
      ..bindVertexArray(_landArray)
      ..bindBuffer(Gl.ARRAY_BUFFER, _landBuffer)
      ..bufferData(
        Gl.ARRAY_BUFFER,
        Float32List.fromList(corners).toJS,
        Gl.DYNAMIC_DRAW,
      )
      ..drawArrays(Gl.TRIANGLES, 0, land);
    _plain.number('uEarth', 1);
    _gl
      ..depthFunc(Gl.ALWAYS)
      ..drawArrays(Gl.TRIANGLES, land, corners.length ~/ 3 - land)
      ..depthFunc(Gl.LEQUAL);
  }

  /// Without perspective the lower rays start under the land, which lies at
  /// [y] from the eye. There they see earth and nothing else.
  static List<double> _earth(Shot shot, double y) {
    final Eye eye = shot.frame.eye;
    final double? tall = eye.tall;
    if (tall == null || eye.up.y < 0.001) return const <double>[];
    final double low = -tall * (1 + eye.shiftY.abs());
    final double top = y / eye.up.y;
    if (top <= low) return const <double>[];
    final double wide =
        tall * shot.frame.width / shot.frame.height * (1 + eye.shiftX.abs());
    final Vector3 ahead = eye.forward * (eye.near + 0.01);
    List<double> corner(double across, double up) {
      final Vector3 at = ahead + eye.right * across + eye.up * up;
      return <double>[at.x, at.y, at.z];
    }

    return <double>[
      ...corner(-wide, top),
      ...corner(-wide, low),
      ...corner(wide, low),
      ...corner(-wide, top),
      ...corner(wide, low),
      ...corner(wide, top),
    ];
  }

  void draw(Shot shot, SkyPicture sky) {
    _dome.use();
    shot
      ..giveAir(_dome, whole: true)
      ..giveWays(_dome);
    _gl
      ..bindVertexArray(_empty)
      ..drawArrays(Gl.TRIANGLES, 0, 3);
    if (sky.hidden || shot.bare) return;
    _gl
      ..enable(Gl.BLEND)
      ..depthMask(false)
      ..blendFunc(Gl.ONE, Gl.ONE);
    _drawDiscs(shot, sky);
    final StageSky? made = shot.frame.stage.sky;
    if (made != null && made.clouds) _drawClouds(shot, sky, made);
    _gl
      ..depthMask(true)
      ..disable(Gl.BLEND);
  }

  void _drawDiscs(Shot shot, SkyPicture sky) {
    if (_discArray == null) _makeDiscs();
    _discs.use();
    shot.giveView(_discs);
    final bool pictured = shot.textures.bind(_discs, 'sky', shot.time);
    _discs.image('uImage', 0);
    _gl.bindVertexArray(_discArray);
    void turned(double degrees) => _discs.matrices(
      'uTurn',
      Shot.narrow(Matrix4.rotationY(-90) * Matrix4.rotationX(degrees)),
    );

    // The client multiplies them by their own strength once more.
    final double bright = sky.stars * sky.stars;
    if (bright > 0) {
      turned(sky.sunAngle);
      _discs
        ..number('uPlain', 1)
        ..four('uTint', bright, bright, bright, 0);
      _gl.drawArrays(Gl.TRIANGLES, 54, _starCorners);
    }
    if (!pictured) return;
    _discs
      ..number('uPlain', 0)
      ..four('uTint', 1, 1, 1, 0);
    turned(sky.sunAngle);
    _gl.drawArrays(Gl.TRIANGLES, 48, 6);
    turned(sky.sunAngle + 180);
    _gl.drawArrays(Gl.TRIANGLES, sky.moonPhase * 6, 6);
  }

  /// Eight moons, the sun and then the stars.
  void _makeDiscs() {
    final List<double> out = <double>[];
    void corners(List<Vector3> c, List<double> uv) {
      for (final int i in const <int>[0, 1, 2, 0, 2, 3]) {
        out.addAll(<double>[c[i].x, c[i].y, c[i].z, uv[i * 2], uv[i * 2 + 1]]);
      }
    }

    for (int i = 0; i < 9; i++) {
      final double half = i == 8 ? 30 : 20;
      final double l = i / 9, r = (i + 1) / 9;
      corners(
        <Vector3>[
          Vector3(-half, 100, -half),
          Vector3(half, 100, -half),
          Vector3(half, 100, half),
          Vector3(-half, 100, half),
        ],
        // The moon hangs the other way round than the sun.
        i == 8
            ? <double>[l, 0, r, 0, r, 1, l, 1]
            : <double>[r, 1, l, 1, l, 0, r, 0],
      );
    }
    final Seeded random = Seeded(10842);
    double side() => random.nextDouble() * 2 - 1;
    for (int i = 0; i < _stars; i++) {
      final Vector3 way = Vector3(side(), side(), side());
      final double size = 0.15 + random.nextDouble() * 0.1;
      final double length = way.dot(way);
      final double turn = random.nextDouble() * math.pi * 2;
      if (length <= 0.01 || length >= 1) continue;
      final Vector3 out = way.normalized;
      final Vector3 level =
          (out.y.abs() > 0.99 ? const Vector3(1, 0, 0) : Vector3.up)
              .cross(out)
              .normalized;
      final Vector3 steep = out.cross(level);
      final double c = math.cos(turn) * size, s = math.sin(turn) * size;
      final Vector3 a = level * c + steep * s, b = steep * c - level * s;
      final Vector3 at = out * 100;
      corners(
        <Vector3>[at - a - b, at + a - b, at + a + b, at - a + b],
        const <double>[0, 0, 0, 0, 0, 0, 0, 0],
      );
    }
    _starCorners = out.length ~/ 5 - 54;
    _discArray = _gl.createVertexArray();
    _gl
      ..bindVertexArray(_discArray)
      ..bufferOf(
        Gl.ARRAY_BUFFER,
        Uint8List.sublistView(Float32List.fromList(out)),
        Gl.STATIC_DRAW,
      )
      ..fields(const <Field>[
        Field(0, 3, Gl.FLOAT, 0),
        Field(1, 2, Gl.FLOAT, 12),
      ], 20);
  }

  void _drawClouds(Shot shot, SkyPicture sky, StageSky made) {
    final TileImage? image = shot.textures.ask('clouds');
    if (image == null || !_seesClouds(shot, made.cloudHeight, image)) return;
    if (!identical(image, _cloudImage)) _makeClouds(image);
    _clouds.use();
    shot.giveView(_clouds);
    _clouds.colour('uTint', sky.clouds);
    final Vector3 eye = shot.eye;
    final double lift = made.cloudHeight - eye.y;
    final double round = image.width * _cell;
    final double east = -made.cloudDrift * 0.03 - eye.x;
    final double south = -0.33 * _cell - eye.z;
    final List<(double, double, _CloudField)> seen =
        <(double, double, _CloudField)>[];
    for (final _CloudField field in _fields) {
      const double wide = _band * _cell;
      double x = east + field.x * _cell, z = south + field.z * _cell;
      // The copy of the pattern that is nearest.
      x -= ((x + wide / 2) / round).roundToDouble() * round;
      z -= ((z + wide / 2) / round).roundToDouble() * round;
      final Vector3 low = Vector3(x, lift, z) + eye;
      if (!shot.frame.space.sees(
        Bounds3(low, low + const Vector3(wide, 4, wide)),
      )) {
        continue;
      }
      seen.add((x - field.x * _cell, z - field.z * _cell, field));
    }
    _gl.bindVertexArray(_cloudArray);
    void all() {
      for (final (double x, double z, _CloudField field) in seen) {
        _clouds.triple('uFrom', x, lift, z);
        _gl.drawArrays(Gl.TRIANGLES, field.first, field.count);
      }
    }

    // First how near they are, then only the nearest side of each.
    _gl
      ..depthMask(true)
      ..colorMask(false, false, false, false);
    all();
    _gl
      ..colorMask(true, true, true, false)
      ..depthMask(false)
      ..depthFunc(Gl.EQUAL)
      ..blendFunc(Gl.ONE, Gl.ONE_MINUS_SRC_ALPHA);
    all();
    _gl
      ..depthFunc(Gl.LEQUAL)
      ..colorMask(true, true, true, true);
  }

  /// Where the eye looks down there is no need to build them.
  static bool _seesClouds(Shot shot, double height, TileImage image) {
    final Vector3 eye = shot.eye;
    final double reach = (image.width / 2 + _band) * _cell;
    return shot.frame.space.sees(
      Bounds3(
        Vector3(eye.x - reach, height, eye.z - reach),
        Vector3(eye.x + reach, height + 4, eye.z + reach),
      ),
    );
  }

  void _makeClouds(TileImage image) {
    _cloudImage = image;
    _fields.clear();
    final int side = image.width;
    bool full(int x, int z) =>
        image.rgba[((z % side) * side + x % side) * 4 + 3] >= 10;
    final List<int> out = <int>[];
    void quad(int face, List<int> c) {
      for (final int i in const <int>[0, 1, 2, 0, 2, 3]) {
        out.addAll(<int>[c[i * 3], c[i * 3 + 1], c[i * 3 + 2], face]);
      }
    }

    for (int fz = 0; fz < side; fz += _band) {
      for (int fx = 0; fx < side; fx += _band) {
        final int first = out.length ~/ 4;
        for (int z = fz; z < fz + _band; z++) {
          void runs(
            bool Function(int x) wanted,
            void Function(int from, int to) make,
          ) {
            int? from;
            for (int x = fx; x <= fx + _band; x++) {
              final bool on = x < fx + _band && wanted(x);
              if (on) from ??= x;
              if (!on && from != null) {
                make(from, x);
                from = null;
              }
            }
          }

          runs((int x) => full(x, z), (int a, int b) {
            quad(0, <int>[a, 0, z, b, 0, z, b, 0, z + 1, a, 0, z + 1]);
            quad(1, <int>[a, 1, z, b, 1, z, b, 1, z + 1, a, 1, z + 1]);
          });
          runs((int x) => full(x, z) && !full(x, z + side - 1), (int a, int b) {
            quad(2, <int>[a, 0, z, b, 0, z, b, 1, z, a, 1, z]);
          });
          runs((int x) => full(x, z) && !full(x, z + 1), (int a, int b) {
            quad(3, <int>[a, 0, z + 1, b, 0, z + 1, b, 1, z + 1, a, 1, z + 1]);
          });
          for (int x = fx; x < fx + _band; x++) {
            if (!full(x, z)) continue;
            if (!full(x + side - 1, z)) {
              quad(4, <int>[x, 0, z, x, 0, z + 1, x, 1, z + 1, x, 1, z]);
            }
            if (!full(x + 1, z)) {
              quad(5, <int>[
                x + 1, 0, z, x + 1, 0, z + 1, //
                x + 1, 1, z + 1, x + 1, 1, z,
              ]);
            }
          }
        }
        _fields.add(_CloudField(fx, fz, first, out.length ~/ 4 - first));
      }
    }
    _cloudArray = _gl.createVertexArray();
    _gl
      ..bindVertexArray(_cloudArray)
      ..bufferOf(
        Gl.ARRAY_BUFFER,
        Uint8List.sublistView(Int16List.fromList(out)),
        Gl.STATIC_DRAW,
      )
      ..fields(const <Field>[Field(0, 4, Gl.SHORT, 0)], 8);
  }
}

/// 64 by 64 cells of the pattern.
final class _CloudField {
  const _CloudField(this.x, this.z, this.first, this.count);

  final int x;
  final int z;
  final int first;
  final int count;
}
