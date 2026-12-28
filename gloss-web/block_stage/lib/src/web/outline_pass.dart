import 'dart:math' as math;

import 'package:web/web.dart' as web;

import '../stage/draws.dart';
import 'gl.dart';
import 'mesh_pass.dart';
import 'shaders/flat_shaders.dart';
import 'shot.dart';
import 'targets.dart';

/// The outline of figures that glow, seen through everything.
final class OutlinePass {
  OutlinePass(this._gl)
    : _rim = Program(_gl, fullVertex, rimFragment),
      _blur = Program(_gl, fullVertex, blurFragment),
      _lay = Program(_gl, fullVertex, layFragment),
      _empty = _gl.createVertexArray()!,
      _one = FlatTarget(_gl),
      _two = FlatTarget(_gl);

  final Gl _gl;
  final Program _rim;
  final Program _blur;
  final Program _lay;
  final web.WebGLVertexArrayObject _empty;
  final FlatTarget _one;
  final FlatTarget _two;

  Iterable<Program> get later => <Program>[_rim, _blur, _lay];

  /// Works out the rim of [draws]. The rim is as wide as the client's on a
  /// screen where a pixel of the page is one pixel.
  void prepare(Shot shot, List<MeshDraw> draws, MeshPass meshes) {
    final int wide = math.max(1, shot.frame.width.round());
    final int high = math.max(1, shot.frame.height.round());
    _one.begin(wide, high);
    _gl
      ..disable(Gl.DEPTH_TEST)
      ..disable(Gl.BLEND)
      ..clearColor(0, 0, 0, 0)
      ..clear(Gl.COLOR_BUFFER_BIT);
    meshes.startMask(shot);
    draws.forEach(meshes.drawMask);
    _gl
      ..bindVertexArray(_empty)
      ..activeTexture(Gl.TEXTURE0);
    _step(_rim, _one, _two, wide, high);
    _blur.use();
    _blur.pair('uStep', 1, 0);
    _step(_blur, _two, _one, wide, high);
    _blur.pair('uStep', 0, 1);
    _step(_blur, _one, _two, wide, high);
    _gl.enable(Gl.DEPTH_TEST);
  }

  void _step(
    Program program,
    FlatTarget from,
    FlatTarget into,
    int wide,
    int high,
  ) {
    into.begin(wide, high);
    program
      ..use()
      ..image('uImage', 0);
    _gl
      ..bindTexture(Gl.TEXTURE_2D, from.texture)
      ..drawArrays(Gl.TRIANGLES, 0, 3);
  }

  /// Lays the rim over the picture, which has to be bound and to blend.
  void lay() {
    _lay
      ..use()
      ..image('uImage', 0);
    _gl
      ..activeTexture(Gl.TEXTURE0)
      ..bindTexture(Gl.TEXTURE_2D, _two.texture)
      ..bindVertexArray(_empty)
      ..drawArrays(Gl.TRIANGLES, 0, 3);
  }

  void forget() {
    _one.forget();
    _two.forget();
  }

  void dispose() {
    _one.dispose();
    _two.dispose();
  }
}
