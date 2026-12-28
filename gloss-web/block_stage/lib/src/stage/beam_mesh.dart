import 'dart:math' as math;

import '../math/matrix4.dart';
import '../math/vector3.dart';
import '../mesh/mesh.dart';
import 'draws.dart';
import 'things.dart';

/// Four sides around a pillar of one block, corners at the ends of the axes.
final Mesh _pillar = () {
  const List<(double, double)> around = <(double, double)>[
    (0, 1),
    (-1, 0),
    (0, -1),
    (1, 0),
  ];
  final MeshBuilder builder = MeshBuilder(quads: 4);
  for (int i = 0; i < 4; i++) {
    final (double x0, double z0) = around[i];
    final (double x1, double z1) = around[(i + 1) % 4];
    builder.quad(
      <double>[x0, 1, z0, x1, 1, z1, x1, 0, z1, x0, 0, z0],
      const <double>[0, 0, 1, 0, 1, 1, 0, 1],
    );
  }
  return builder.build();
}();

/// The core that turns and the pale hull that does not.
List<MeshDraw> beamDraws(LightBeam beam, double time, double distance) {
  final double turn = time % 40;
  final double drift = -turn * 0.2 - (-turn * 0.1).floorToDouble();
  final double shift = drift - drift.floorToDouble() - 1;
  // Far away it gets wider, or it would be thinner than a pixel.
  final double wide = math.max(1, distance / 96);
  MeshDraw pillar(double radius, double degrees, double scaleV, int tint) =>
      MeshDraw(
        meshes: <Mesh>[_pillar],
        matrices: <Matrix4>[
          Matrix4.translation(beam.foot) *
              Matrix4.rotationY(degrees) *
              Matrix4.scale(radius, beam.height, radius),
        ],
        texture: 'beam',
        distance: distance,
        tint: tint,
        mixed: tint >>> 24 != 255,
        thin: tint >>> 24 != 255,
        scaleV: scaleV,
        shiftV: shift,
      );
  final int colour = beam.colour & 0xFFFFFF;
  return <MeshDraw>[
    pillar(
      beam.core * wide,
      turn * 2.25 - 45,
      beam.height * 0.5 / beam.core,
      0xFF000000 | colour,
    ),
    pillar(beam.hull * wide * math.sqrt2, 45, beam.height, 32 << 24 | colour),
  ];
}

Bounds3 boundsOfBeam(LightBeam beam) => Bounds3(
  beam.foot - Vector3(beam.hull, 0, beam.hull),
  beam.foot + Vector3(beam.hull, beam.height, beam.hull),
);
