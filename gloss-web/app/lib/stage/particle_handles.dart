import 'package:block_stage/block_stage.dart';

import '../logic/gloss_particle_preview.dart';
import '../model/particle_layer.dart';
import '../model/vec3.dart';
import '../property/json_path.dart';
import 'slots.dart' show StageCursor;
import 'stage_situation.dart';
import 'world_handles.dart';

/// What is dragged of the particle layer at [root] of the document: the ends of its shape,
/// where it lies, its room around the text and the way of a trail.
List<StageThing> particleHandles(
  String key,
  StageSituation now,
  GlossParticleLayer layer,
  JsonPath root, {
  required ParticleFrame frame,
  required List<Vec3> points,
  required List<GlossParticleRect> targets,
}) {
  if (points.isEmpty) return const <StageThing>[];
  final _Layer at = _Layer(
    WorldHandles(now, '$key/layer', roots: <JsonPath>[root]),
    layer,
    frame,
  );
  final GlossParticleGeometry shape = layer.geometry;
  final Vec3 middle = targets.isEmpty
      ? Vec3.zero()
      : Vec3(targets.first.x, targets.first.y, targets.first.z);
  switch (shape.type) {
    case 'line':
      at
        ..end('from', const JsonPath('geometry.from'), shape.from)
        ..end('to', const JsonPath('geometry.to'), shape.to);
    case 'polyline':
      for (final (int index, GlossParticleAnchor point)
          in shape.points.indexed) {
        at.end('point-$index', JsonPath('geometry.points[$index]'), point);
      }
    case 'point':
      break;
    default:
      at.padding(
        targets.isEmpty ? (shape.width ?? 0) / 2 : targets.first.width / 2,
        middle,
      );
  }
  at.offset(middle);
  if (points.length > 1) at.spacing(points);
  if (layer.particle.isTrail) at.travel(points.first);
  now.grips.addAll(at.handles.grips);
  return at.handles.things;
}

final class _Layer {
  _Layer(this.handles, this.layer, this.frame);

  final WorldHandles handles;
  final GlossParticleLayer layer;
  final ParticleFrame frame;

  late final Vector3 _right = _vector(frame.right);
  late final Vector3 _up = _vector(frame.up);
  late final Vector3 _back = _vector(frame.back);

  Vector3 _world(Vec3 local) => _vector(frame.world(local, layer.placement));

  /// Most shapes lie in the plane of their text, so a drag stays in it. Seen
  /// from its edge that plane is of no use.
  Vector3? get _plane =>
      _back.dot(handles.now.eye.forward).abs() > .35 ? _back : null;

  /// [value] and how far it was dragged, in the directions of the layer.
  void _write(JsonPath path, Vec3 value, Vector3 moved, bool shift) =>
      handles.put3(
        path,
        Vector3(
          value.x + moved.dot(_right),
          value.y + moved.dot(_up),
          value.z + moved.dot(_back),
        ),
        shift: shift,
      );

  void end(String name, JsonPath path, GlossParticleAnchor? anchor) {
    final Vec3? local = anchor?.position;
    if (local == null) return;
    final Vector3 at = _world(local);
    handles.dot(
      name,
      at,
      plane: _plane,
      onMove: (Vector3 to, bool shift) => _write(path, local, to - at, shift),
    );
  }

  void offset(Vec3 middle) {
    final Vec3 offset = layer.placement.offset;
    final Vector3 at = _world(middle);
    handles.dot(
      'offset',
      at,
      plane: _plane,
      crossed: true,
      onMove: (Vector3 to, bool shift) =>
          _write(const JsonPath('placement.offset'), offset, to - at, shift),
    );
  }

  void padding(double half, Vec3 middle) => handles.along(
    'padding',
    path: const JsonPath('geometry.padding'),
    from: _world(Vec3(middle.x + half, middle.y, middle.z)),
    way: _right,
    value: layer.geometry.padding,
    min: 0,
    max: 16,
    cursor: StageCursor.resizeHorizontal,
  );

  void spacing(List<Vec3> points) {
    final Vector3 from = _world(points[0]), to = _world(points[1]);
    if ((to - from).length < 1e-4) return;
    handles.along(
      'spacing',
      path: const JsonPath('geometry.spacing'),
      from: from,
      way: (to - from).normalized,
      value: layer.geometry.spacing,
      min: .02,
      max: 16,
      step: .05,
    );
  }

  void travel(Vec3 first) {
    final Vec3 travel = layer.particle.travel ?? Vec3.zero();
    final Vector3 from = _world(first);
    final Vector3 tip = from + _vector(frame.direction(travel));
    handles
      ..line('way', <Vector3>[from, tip])
      ..dot(
        'travel',
        tip,
        plane: _plane,
        onMove: (Vector3 to, bool shift) =>
            _write(const JsonPath('particle.travel'), travel, to - tip, shift),
      );
  }
}

Vector3 _vector(Vec3 v) => Vector3(v.x, v.y, v.z);
