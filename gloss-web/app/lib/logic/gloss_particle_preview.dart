/// What a particle layer shows: the boxes of the text it follows, the points of
/// its shape, and which of them a tick lights.
library;

import 'dart:math' as math;

import '../model/model.dart';
import 'gloss_particle_text.dart';
import 'java_long.dart';
import 'java_numbers.dart';
import 'text/font_widths.dart';
import 'world/config_defaults.dart';

part 'particle_text_layout.dart';

List<Vec3> glossSampleParticleGeometry(
  GlossParticleGeometry geometry,
  List<GlossParticleRect> targets, {
  int maximum = ConfigDefaults.particlePoints,
}) {
  final int limit = math.max(1, maximum);
  final List<Vec3> output = <Vec3>[];
  if (geometry.type == 'line') {
    final Vec3? from = geometry.from?.position;
    final Vec3? to = geometry.to?.position;
    if (from != null && to != null) {
      _addLine(output, from, to, geometry.spacing, limit, true);
    }
    return List<Vec3>.unmodifiable(output);
  }
  if (geometry.type == 'polyline') {
    _addPath(
      output,
      <Vec3>[
        for (final GlossParticleAnchor point in geometry.points)
          ?point.position,
      ],
      geometry.spacing,
      limit,
    );
    return List<Vec3>.unmodifiable(output);
  }
  final List<GlossParticleRect> activeTargets = targets.isEmpty
      ? <GlossParticleRect>[
          GlossParticleRect(
            x: 0,
            y: 0,
            z: 0,
            width: geometry.width ?? 0,
            height: geometry.height ?? 0,
            depth: geometry.depth ?? 0,
          ),
        ]
      : targets;
  for (final GlossParticleRect target in activeTargets) {
    if (output.length >= limit) break;
    _sampleTarget(output, geometry, target, limit);
  }
  return List<Vec3>.unmodifiable(output);
}

/// The points of a layer in the world. [locate] finds an anchor; nothing shows
/// when it cannot find one of them.
List<Vec3> glossSampleWorldParticles(
  GlossParticleGeometry geometry,
  Vec3? Function(GlossParticleAnchor anchor) locate, {
  int maximum = ConfigDefaults.particlePoints,
}) {
  final List<GlossParticleAnchor?> anchors = switch (geometry.type) {
    'line' => <GlossParticleAnchor?>[geometry.from, geometry.to],
    'polyline' => geometry.points,
    _ => const <GlossParticleAnchor?>[],
  };
  final List<Vec3> path = <Vec3>[
    for (final GlossParticleAnchor? anchor in anchors)
      if (anchor != null) ?locate(anchor),
  ];
  if (path.length != anchors.length) return const <Vec3>[];
  final List<Vec3> output = <Vec3>[];
  _addPath(output, path, geometry.spacing, math.max(1, maximum));
  return output;
}

void _addPath(List<Vec3> output, List<Vec3> path, double spacing, int limit) {
  for (int index = 1; index < path.length; index++) {
    _addLine(output, path[index - 1], path[index], spacing, limit, index == 1);
  }
}

List<Vec3> glossSelectParticlePattern(
  List<Vec3> samples,
  GlossParticleEmission emission,
  int tick,
) {
  if (samples.isEmpty || emission.pattern == 'steady') return samples;
  final int period = math.max(1, emission.periodTicks);
  final int phase = _floorMod(tick + emission.seed, period);
  return switch (emission.pattern) {
    'chase' || 'scan' => <Vec3>[
      samples[((phase * samples.length) ~/ period) % samples.length],
    ],
    'corners' => _corners(samples),
    'pulse' => phase * 2 < period ? samples : const <Vec3>[],
    'twinkle' => _twinkle(samples, emission.seed, tick),
    _ => samples,
  };
}

List<Vec3> glossParticlePreviewPoints(
  GlossParticleLayer layer,
  List<GlossParticleRect> targets,
  int tick, {
  int maximum = ConfigDefaults.particlePoints,
}) {
  final List<Vec3> samples = glossSampleParticleGeometry(
    layer.geometry,
    targets,
    maximum: maximum,
  );
  final GlossParticleSpec particle = layer.particle;
  if (!particle.isTrail) {
    return glossSelectParticlePattern(samples, layer.emission, tick);
  }
  final Vec3 travel = particle.travel ?? Vec3.zero();
  final int interval = layer.emission.intervalTicks.clamp(1, 200);
  final int duration = (particle.durationTicks ?? 20).clamp(1, 1200);
  final List<Vec3> output = <Vec3>[];
  for (
    int age = _floorMod(tick, interval);
    age < duration && output.length < maximum;
    age += interval
  ) {
    final double progress = age / duration;
    for (final Vec3 point in glossSelectParticlePattern(
      samples,
      layer.emission,
      tick - age,
    )) {
      _add(
        output,
        Vec3(
          point.x + travel.x * progress,
          point.y + travel.y * progress,
          point.z + travel.z * progress,
        ),
        maximum,
      );
    }
  }
  return List<Vec3>.unmodifiable(output);
}

void _sampleTarget(
  List<Vec3> output,
  GlossParticleGeometry geometry,
  GlossParticleRect target,
  int limit,
) {
  final double padding = geometry.padding;
  final GlossParticleRect expanded = GlossParticleRect(
    x: target.x,
    y: target.y,
    z: target.z,
    width: target.width + padding * 2,
    height: target.height + padding * 2,
    depth: target.depth + padding * 2,
  );
  switch (geometry.type) {
    case 'point':
      _add(output, Vec3(expanded.x, expanded.y, expanded.z), limit);
    case 'filledPlane' || 'glyphFill':
      _addPlane(output, expanded, geometry.spacing, limit);
    case 'cuboid':
      _addCuboid(output, expanded, geometry.spacing, limit);
    case 'letterBounds' || 'glyphOutline' || 'outline':
      _addOutline(output, expanded, geometry.spacing, limit);
  }
}

void _addPlane(
  List<Vec3> output,
  GlossParticleRect target,
  double spacing,
  int limit,
) {
  final double left = target.x - target.width / 2;
  final double bottom = target.y - target.height / 2;
  final int columns = _segments(target.width, spacing);
  final int rows = _segments(target.height, spacing);
  for (int row = 0; row <= rows && output.length < limit; row++) {
    final double y = bottom + target.height * row / rows;
    for (int column = 0; column <= columns && output.length < limit; column++) {
      final double x = left + target.width * column / columns;
      _add(output, Vec3(x, y, target.z), limit);
    }
  }
}

void _addOutline(
  List<Vec3> output,
  GlossParticleRect target,
  double spacing,
  int limit,
) {
  final double halfWidth = target.width / 2;
  final double halfHeight = target.height / 2;
  final Vec3 bottomLeft = Vec3(
    target.x - halfWidth,
    target.y - halfHeight,
    target.z,
  );
  final Vec3 bottomRight = Vec3(
    target.x + halfWidth,
    target.y - halfHeight,
    target.z,
  );
  final Vec3 topRight = Vec3(
    target.x + halfWidth,
    target.y + halfHeight,
    target.z,
  );
  final Vec3 topLeft = Vec3(
    target.x - halfWidth,
    target.y + halfHeight,
    target.z,
  );
  _addLine(output, bottomLeft, bottomRight, spacing, limit, true);
  _addLine(output, bottomRight, topRight, spacing, limit, false);
  _addLine(output, topRight, topLeft, spacing, limit, false);
  _addLine(output, topLeft, bottomLeft, spacing, limit, false);
}

void _addCuboid(
  List<Vec3> output,
  GlossParticleRect target,
  double spacing,
  int limit,
) {
  final double halfWidth = target.width / 2;
  final double halfHeight = target.height / 2;
  final double halfDepth = target.depth / 2;
  final List<Vec3> corners = <Vec3>[
    Vec3(target.x - halfWidth, target.y - halfHeight, target.z - halfDepth),
    Vec3(target.x + halfWidth, target.y - halfHeight, target.z - halfDepth),
    Vec3(target.x + halfWidth, target.y + halfHeight, target.z - halfDepth),
    Vec3(target.x - halfWidth, target.y + halfHeight, target.z - halfDepth),
    Vec3(target.x - halfWidth, target.y - halfHeight, target.z + halfDepth),
    Vec3(target.x + halfWidth, target.y - halfHeight, target.z + halfDepth),
    Vec3(target.x + halfWidth, target.y + halfHeight, target.z + halfDepth),
    Vec3(target.x - halfWidth, target.y + halfHeight, target.z + halfDepth),
  ];
  const List<List<int>> edges = <List<int>>[
    <int>[0, 1],
    <int>[1, 2],
    <int>[2, 3],
    <int>[3, 0],
    <int>[4, 5],
    <int>[5, 6],
    <int>[6, 7],
    <int>[7, 4],
    <int>[0, 4],
    <int>[1, 5],
    <int>[2, 6],
    <int>[3, 7],
  ];
  for (int index = 0; index < edges.length && output.length < limit; index++) {
    final List<int> edge = edges[index];
    _addLine(
      output,
      corners[edge[0]],
      corners[edge[1]],
      spacing,
      limit,
      index == 0,
    );
  }
}

void _addLine(
  List<Vec3> output,
  Vec3 from,
  Vec3 to,
  double spacing,
  int limit,
  bool includeStart,
) {
  final double dx = to.x - from.x;
  final double dy = to.y - from.y;
  final double dz = to.z - from.z;
  final double length = math.sqrt(dx * dx + dy * dy + dz * dz);
  final int segments = _segments(length, spacing);
  final int start = includeStart ? 0 : 1;
  for (int index = start; index <= segments && output.length < limit; index++) {
    final double progress = index / segments;
    _add(
      output,
      Vec3(
        from.x + dx * progress,
        from.y + dy * progress,
        from.z + dz * progress,
      ),
      limit,
    );
  }
}

int _segments(double length, double spacing) =>
    math.max(1, (length / spacing).ceil());

void _add(List<Vec3> output, Vec3 point, int limit) {
  if (output.length < limit) output.add(point);
}

List<Vec3> _corners(List<Vec3> samples) {
  if (samples.length <= 4) return samples;
  final int last = samples.length - 1;
  return <Vec3>[
    samples[0],
    samples[last ~/ 3],
    samples[last * 2 ~/ 3],
    samples[last],
  ];
}

const JavaLong _twinkleStep = JavaLong(0x9E3779B9, 0x7F4A7C15);

List<Vec3> _twinkle(List<Vec3> samples, int seed, int tick) {
  final int count = math.max(1, samples.length ~/ 8);
  JavaLong state = JavaLong.of(seed) ^ JavaLong.of(tick) * _twinkleStep;
  return <Vec3>[
    for (int index = 0; index < count; index++)
      samples[(state = _scrambled(state)).floorMod(samples.length)],
  ];
}

JavaLong _scrambled(JavaLong value) {
  JavaLong state = value ^ value >>> 12;
  state = state ^ state << 25;
  return state ^ state >>> 27;
}

int _floorMod(int value, int modulus) =>
    ((value % modulus) + modulus) % modulus;

/// The directions a thing gives its particles: a port of `ParticleFrame`.
final class ParticleFrame {
  const ParticleFrame({
    required this.origin,
    required this.right,
    required this.up,
    required this.back,
  });

  final Vec3 origin;
  final Vec3 right;
  final Vec3 up;
  final Vec3 back;

  Vec3 world(Vec3 local, GlossParticlePlacement placement) {
    final double depth = switch (placement.layer) {
      'behind' => placement.depth,
      'front' => -placement.depth,
      _ => 0,
    };
    final Vec3 moved = direction(
      Vec3(
        local.x + placement.offset.x,
        local.y + placement.offset.y,
        local.z + placement.offset.z + depth,
      ),
    );
    return Vec3(origin.x + moved.x, origin.y + moved.y, origin.z + moved.z);
  }

  /// Which way a `travel` of the layer goes.
  Vec3 direction(Vec3 local) => Vec3(
    right.x * local.x + up.x * local.y + back.x * local.z,
    right.y * local.x + up.y * local.y + back.y * local.z,
    right.z * local.x + up.z * local.y + back.z * local.z,
  );
}

/// When each layer of one thing last emitted: `ParticleCadence`.
final class ParticleCadence {
  final Map<String, int> _emitted = <String, int>{};

  /// Whether [layer] emits at [tick]; it counts as emitted when it does.
  bool emits(GlossParticleLayer layer, int tick) {
    final int? previous = _emitted[layer.id];
    if (previous != null &&
        tick >= previous &&
        tick - previous < layer.emission.intervalTicks) {
      return false;
    }
    _emitted[layer.id] = tick;
    return true;
  }
}

/// How many particles one tick may still send.
final class ParticleBudget {
  ParticleBudget(this.limit);

  final int limit;
  int _tick = -1;
  int _used = 0;

  /// What the server and [viewer] together let through of [requested].
  int admit(ParticleBudget viewer, int tick, int requested) {
    final int reserved = _reserve(tick, requested);
    if (reserved == 0) return 0;
    final int admitted = viewer._reserve(tick, reserved);
    _used -= reserved - admitted;
    return admitted;
  }

  int _reserve(int tick, int requested) {
    if (tick < _tick || requested <= 0) return 0;
    if (tick > _tick) {
      _tick = tick;
      _used = 0;
    }
    final int admitted = math.min(requested, math.max(0, limit - _used));
    _used += admitted;
    return admitted;
  }
}
