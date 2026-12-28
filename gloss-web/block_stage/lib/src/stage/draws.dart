import 'dart:typed_data';

import '../math/matrix4.dart';
import '../math/vector3.dart';
import '../mesh/mesh.dart';
import '../sky/stage_sky.dart';
import 'things.dart';

/// Meshes that go to the graphics card in one call.
final class MeshDraw {
  const MeshDraw({
    required this.meshes,
    required this.matrices,
    required this.texture,
    required this.distance,
    this.order = 0,
    this.light,
    this.sides = false,
    this.tint = 0xFFFFFFFF,
    this.ink = 1,
    this.plate = true,
    this.hurt = false,
    this.glint = Glint.none,
    this.mixed = false,
    this.through = false,
    this.thin = false,
    this.glow,
    this.scaleV = 1,
    this.shiftV = 0,
  });

  /// The most meshes one call may hold.
  static const int most = 24;

  final List<Mesh> meshes;
  final List<Matrix4> matrices;
  final String texture;

  /// From the eye, to draw what mixes from back to front.
  final double distance;

  /// Decides between those at the same distance, lower ones first.
  final int order;

  /// Null keeps the light the mesh brings along.
  final StageLight? light;
  final bool sides;
  final int tint;

  /// Opacity of everything above layer 0.
  final double ink;

  /// Whether layer 0 is drawn.
  final bool plate;
  final bool hurt;
  final Glint glint;
  final bool mixed;

  /// Drawn over what is in front of it.
  final bool through;

  /// Hides nothing that is drawn after it.
  final bool thin;
  final int? glow;

  /// Stretches and moves the texture along its height.
  final double scaleV;
  final double shiftV;
}

final class LineDraw {
  const LineDraw(this.ends, this.colour, this.width, {required this.through});

  final Float32List ends;
  final int colour;
  final double width;
  final bool through;
}

enum DrawnKind { figure, text, particles, beam, lines }

/// A place on the canvas in pixels of the page.
final class ScreenPoint {
  const ScreenPoint(this.x, this.y);

  final double x;
  final double y;

  @override
  bool operator ==(Object other) =>
      other is ScreenPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => '($x, $y)';
}

/// What a picture shows of one thing, for a page and for a test.
final class Drawn {
  const Drawn({
    required this.key,
    required this.kind,
    required this.place,
    required this.size,
    required this.distance,
    required this.colour,
    required this.opacity,
    required this.light,
    required this.corners,
    this.text,
    this.plate,
    this.glow,
    this.burns = false,
    this.parts = const <String>[],
    this.count = 1,
  });

  final String key;
  final DrawnKind kind;

  /// Where it stands in the world.
  final Vector3 place;

  /// Blocks across, up and along. A text has no depth.
  final Vector3 size;

  final double distance;

  /// Tint of a figure, first colour of a text, colour of a beam or a line.
  final int colour;
  final double opacity;
  final StageLight light;

  /// Its outline on the canvas, clockwise from the top left. Null when a part
  /// of it is behind the eye.
  final List<ScreenPoint>? corners;

  final String? text;
  final int? plate;
  final int? glow;
  final bool burns;
  final List<String> parts;

  /// How many particles.
  final int count;
}

/// Why a thing of the stage is not in the picture.
enum Unseen {
  tooFar,
  outOfView,

  /// A text seen from behind.
  turnedAway,
  empty,
}
