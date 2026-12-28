import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../math/vector3.dart';
import '../particles/particle_field.dart';
import '../stage/draws.dart';
import 'gl.dart';
import 'shaders/flat_shaders.dart';
import 'shot.dart';

/// Particles and lines, one instance each.
final class FlatPass {
  FlatPass(this._gl)
    : _particles = Program(_gl, particleVertex, particleFragment),
      _lines = Program(_gl, lineVertex, lineFragment);

  final Gl _gl;
  final Program _particles;
  final Program _lines;

  Iterable<Program> get later => <Program>[_particles, _lines];

  static const List<Field> _particleFields = <Field>[
    Field(0, 4, Gl.FLOAT, 0, each: 1),
    Field(1, 4, Gl.UNSIGNED_SHORT, 16, unit: true, each: 1),
    Field(2, 4, Gl.UNSIGNED_BYTE, 24, unit: true, each: 1),
    Field(3, 1, Gl.FLOAT, 28, each: 1),
    Field(4, 2, Gl.UNSIGNED_BYTE, 32, each: 1),
  ];

  late final _Stream _sprites = _Stream(
    _gl,
    _particleFields,
    ParticleBatch.stride,
  );
  late final _Stream _segments = _Stream(_gl, const <Field>[
    Field(0, 3, Gl.FLOAT, 0, each: 1),
    Field(1, 3, Gl.FLOAT, 12, each: 1),
  ], 24);

  void startParticles(Shot shot) {
    _particles.use();
    final Vector3 eye = shot.eye;
    final Vector3 right = shot.frame.eye.right, up = shot.frame.eye.up;
    shot
      ..giveView(_particles)
      ..giveAir(_particles);
    _particles
      ..image('uImage', 0)
      ..image('uLamps', 1)
      ..triple('uEye', eye.x, eye.y, eye.z)
      ..triple('uRight', right.x, right.y, right.z)
      ..triple('uUp', up.x, up.y, up.z);
  }

  void drawParticles(Shot shot, ParticleBatch batch) {
    if (batch.count == 0) return;
    if (!shot.textures.bind(_particles, batch.texture, shot.time)) return;
    _particles.number('uBlends', batch.blends ? 1 : 0);
    _sprites.draw(batch.bytes, batch.count);
  }

  void drawLines(
    Shot shot,
    Iterable<LineDraw> lines,
    double pixels, {
    required bool through,
  }) {
    if (lines.isEmpty) return;
    _lines.use();
    final Vector3 eye = shot.eye;
    shot
      ..giveView(_lines)
      ..giveAir(_lines);
    _lines
      ..triple('uEye', eye.x, eye.y, eye.z)
      ..number('uFogged', through ? 0 : 1);
    for (final LineDraw line in lines) {
      _lines
        ..colour('uTint', line.colour)
        ..triple(
          'uCanvas',
          shot.pixelsWide.toDouble(),
          shot.pixelsHigh.toDouble(),
          line.width * pixels,
        );
      _segments.draw(Uint8List.sublistView(line.ends), line.ends.length ~/ 6);
    }
  }
}

/// A buffer that is filled anew for each call.
final class _Stream {
  _Stream(this._gl, List<Field> fields, this.stride)
    : _array = _gl.createVertexArray()!,
      _buffer = _gl.createBuffer()! {
    _gl
      ..bindVertexArray(_array)
      ..bindBuffer(Gl.ARRAY_BUFFER, _buffer)
      ..fields(fields, stride);
  }

  final Gl _gl;
  final int stride;
  final web.WebGLVertexArrayObject _array;
  final web.WebGLBuffer _buffer;

  void draw(Uint8List bytes, int count) => _gl
    ..bindVertexArray(_array)
    ..bindBuffer(Gl.ARRAY_BUFFER, _buffer)
    // A new store, so that nothing waits for the picture before.
    ..bufferData(
      Gl.ARRAY_BUFFER,
      math.max(bytes.length, stride).toJS,
      Gl.STREAM_DRAW,
    )
    ..bufferSubData(Gl.ARRAY_BUFFER, 0, bytes.toJS)
    ..drawArraysInstanced(Gl.TRIANGLE_STRIP, 0, 4, count);
}
