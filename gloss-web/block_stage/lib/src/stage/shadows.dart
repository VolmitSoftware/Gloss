import 'dart:math' as math;

import '../ground/ground.dart';
import '../math/vector3.dart';
import '../mesh/mesh.dart';
import '../sky/stage_sky.dart';
import 'stage.dart';
import 'things.dart';

/// The round shadows under figures, laid on the blocks below them.
final class ShadowMesh {
  ShadowMesh(this.stage, this.eye);

  final Stage stage;
  final Vector3 eye;
  final MeshBuilder _builder = MeshBuilder();

  Mesh? build() => _builder.isEmpty ? null : _builder.build();

  void add(Figure figure) {
    final Vector3 foot = figure.place.translation;
    final double away = foot.distanceTo(eye);
    // Fades with the distance and is gone after 16 blocks.
    final double strength =
        (1 - away * away / 256) * figure.shadowStrength * figure.opacity;
    if (strength <= 0) return;
    final double radius = math.min(32, figure.shadow);
    final double deep = math.min(strength * 2 - 1, radius);
    final double lowest = (foot.y - deep).floorToDouble();
    final Ground? ground = stage.ground;
    for (
      int z = (foot.z - radius).floor();
      z <= (foot.z + radius).floor();
      z++
    ) {
      for (
        int x = (foot.x - radius).floor();
        x <= (foot.x + radius).floor();
        x++
      ) {
        final double? top = ground?.surfaceBelow(x + 0.5, z + 0.5, foot.y);
        if (top == null || top < lowest) continue;
        final StageLight light = ground!.lightAt(
          Vector3(x + 0.5, top + 0.5, z + 0.5),
        );
        final double level = math.max(light.sky, light.block);
        if (level <= 3) continue;
        final double l = level / 15;
        final double alpha =
            (strength - (foot.y - top) * 0.5) * 0.5 * (l / (4 - 3 * l));
        if (alpha <= 0) continue;
        final double x0 = math.max(foot.x - radius, x * 1.0);
        final double x1 = math.min(foot.x + radius, x + 1.0);
        final double z0 = math.max(foot.z - radius, z * 1.0);
        final double z1 = math.min(foot.z + radius, z + 1.0);
        double u(double at) => (at - foot.x) / 2 / radius + 0.5;
        double v(double at) => (at - foot.z) / 2 / radius + 0.5;
        _builder.quad(
          <double>[x0, top, z0, x1, top, z0, x1, top, z1, x0, top, z1],
          <double>[u(x0), v(z0), u(x1), v(z0), u(x1), v(z1), u(x0), v(z1)],
          colour: (math.min(1, alpha) * 255).round() << 24 | 0xFFFFFF,
          layer: 2,
          normal: Vector3.up,
        );
      }
    }
  }
}
