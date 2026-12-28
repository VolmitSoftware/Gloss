import 'dart:typed_data';

import '../math/matrix4.dart';
import '../math/vector3.dart';
import '../mesh/mesh.dart';
import '../sky/stage_sky.dart';
import '../stage/draws.dart';
import '../stage/things.dart';
import 'gl.dart';
import 'meshes.dart';
import 'shaders/mesh_shader.dart';
import 'shot.dart';

/// Where the two lights of a picture stand.
final class Lamps {
  const Lamps(this.first, this.second);

  static final Lamps world = Lamps(
    const Vector3(0.2, 1, -0.7).normalized,
    const Vector3(-0.2, 1, 0.7).normalized,
  );

  final Vector3 first;
  final Vector3 second;
}

/// Draws everything made of quads.
final class MeshPass {
  MeshPass(Gl gl, this.meshes)
    : _gl = gl,
      _cut = Program(gl, meshVertex, meshFragment, defines: '#define CUT'),
      _mixed = Program(gl, meshVertex, meshFragment),
      _mask = Program(gl, meshVertex, maskFragment);

  final Gl _gl;
  final CardMeshes meshes;
  final Program _cut;
  final Program _mixed;
  final Program _mask;

  Iterable<Program> get first => <Program>[_cut, _mixed];
  Iterable<Program> get later => <Program>[_mask];

  late Program _program;
  late Shot _shot;
  final Float32List _places = Float32List(16 * MeshDraw.most);

  /// [clear] when there is nothing behind the picture, [hard] when each pixel
  /// has one sample only.
  void startCut(
    Shot shot,
    Lamps? lamps, {
    required bool clear,
    required bool hard,
  }) {
    _start(_cut, shot, lamps);
    _cut
      ..number('uClear', clear ? 1 : 0)
      ..number('uHard', hard ? 1 : 0);
  }

  /// [clear] for what no fog hides.
  void startMixed(Shot shot, Lamps? lamps, {bool clear = false}) {
    _start(_mixed, shot, lamps);
    if (clear) shot.giveAir(_mixed, clear: true);
  }

  void startMask(Shot shot) => _start(_mask, shot, null);

  void _start(Program program, Shot shot, Lamps? lamps) {
    final Lamps two = lamps ?? Lamps.world;
    _program = program;
    _shot = shot;
    program.use();
    shot.giveView(program);
    program
      ..image('uImage', 0)
      ..image('uLamps', 1)
      ..image('uGlintImage', 2)
      ..triple('uSunA', two.first.x, two.first.y, two.first.z)
      ..triple('uSunB', two.second.x, two.second.y, two.second.z);
    shot.giveAir(program);
  }

  void draw(MeshDraw draw) {
    if (!_shot.textures.bind(_program, draw.texture, _shot.time)) return;
    for (int i = 0; i < draw.matrices.length; i++) {
      _place(draw.matrices[i], i);
    }
    _look(
      light: draw.light,
      tint: draw.tint,
      sides: draw.sides,
      scaleV: draw.scaleV,
      shiftV: draw.shiftV,
      ink: draw.ink,
      plate: draw.plate,
    );
    _program.number('uHurt', draw.hurt ? 1 : 0);
    _glint(draw.glint, draw.texture);
    _send(draw.matrices.length, draw.meshes);
  }

  /// Quads that already lie in the world, with their own light.
  void drawLand(Mesh mesh, String texture) {
    if (mesh.isEmpty) return;
    if (!_shot.textures.bind(_program, texture, _shot.time)) return;
    _place(Matrix4.identity(), 0);
    _look();
    _program
      ..number('uHurt', 0)
      ..four('uGlint', 0, 0, 0, 0);
    _send(1, <Mesh>[mesh]);
  }

  void drawMask(MeshDraw draw) {
    if (!_shot.textures.bind(_program, draw.texture, _shot.time)) return;
    for (int i = 0; i < draw.matrices.length; i++) {
      _place(draw.matrices[i], i);
    }
    _look(tint: draw.tint);
    _program.colour('uGlow', draw.glow!);
    _send(draw.matrices.length, draw.meshes);
  }

  void _send(int count, List<Mesh> made) {
    _program.matrices(
      'uModel',
      Float32List.sublistView(_places, 0, count * 16),
    );
    meshes.draw(made);
  }

  void _place(Matrix4 matrix, int index) {
    final int at = index * 16;
    _places.setAll(at, matrix.storage);
    final Vector3 eye = _shot.eye;
    _places[at + 12] = matrix.storage[12] - eye.x;
    _places[at + 13] = matrix.storage[13] - eye.y;
    _places[at + 14] = matrix.storage[14] - eye.z;
  }

  void _look({
    StageLight? light,
    int tint = 0xFFFFFFFF,
    bool sides = false,
    double scaleV = 1,
    double shiftV = 0,
    double ink = 1,
    bool plate = true,
  }) => _program
    ..four(
      'uLight',
      light?.sky ?? 0,
      light?.block ?? 0,
      light == null ? 0 : 1,
      0,
    )
    ..colour('uTint', tint)
    ..number('uSides', sides ? 1 : 0)
    ..four('uTurn', scaleV, shiftV, ink, plate ? 1 : 0);

  void _glint(Glint glint, String texture) {
    if (glint == Glint.none) {
      _program.four('uGlint', 0, 0, 0, 0);
      return;
    }
    final String name = glint == Glint.item ? 'glint' : 'glint_armor';
    _gl.activeTexture(Gl.TEXTURE2);
    if (!_shot.textures.bindPlain(name, _shot.time)) return;
    final (double u, double v) = switch (glint) {
      // On a sheet a tile of 16 pixels is an eighth of the pattern.
      Glint.item => (
        (_shot.textures[texture]?.width ?? 16) / 128,
        (_shot.textures[texture]?.height ?? 16) / 128,
      ),
      Glint.figure => (0.5, 0.5),
      _ => (0.16, 0.16),
    };
    final double ms = _shot.time * 200;
    _program
      ..four('uGlint', u, v, 0.75, 1)
      ..matrices(
        'uGlintTurn',
        Shot.narrow(
          Matrix4.translation(
                Vector3(-(ms % 110000) / 110000, (ms % 30000) / 30000, 0),
              ) *
              Matrix4.rotationZ(10),
        ),
      );
  }
}
