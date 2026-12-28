import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../logic/canvas/particle_letters.dart';
import '../../logic/gloss_particle_preview.dart';
import '../../logic/gloss_particle_text.dart';
import '../../logic/mc_text.dart';
import '../../model/model.dart';
import '../../preview/menu_place.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_particles.dart';
import 'menu_things.dart';

/// The particles of a menu (`MenuSession.emitParticleLayers`).
List<StageThing> menuParticles(
  String key,
  List<MenuPart> parts,
  List<GlossParticleLayer> layers, {
  required MenuPlace place,
  required StageSituation now,
}) {
  if (layers.isEmpty) return const <StageThing>[];
  final Vector3 eyes = now.eye.place;
  final MenuPlane middle = place.plane(place.origin);
  List<GlossParticleLayer> of(bool Function(String scope) wanted) =>
      <GlossParticleLayer>[
        for (final GlossParticleLayer layer in layers)
          if (wanted(layer.target.scope)) layer,
      ];
  return <StageThing>[
    if (projectionOf(parts, eyes) case (
      final ParticleFrame frame,
      final GlossParticleRect all,
    ))
      ...particlesOf(
        '$key/all',
        now: now,
        layers: of((String scope) => scope == 'projection'),
        frame: frame,
        targets: (GlossParticleLayer _) => <GlossParticleRect>[all],
      ),
    ...particlesOf(
      '$key/middle',
      now: now,
      layers: of((String scope) => scope == 'local'),
      frame: _frameOf(middle),
      targets: (GlossParticleLayer _) => const <GlossParticleRect>[],
    ),
    for (final MenuPart part in parts)
      ...particlesOf(
        '$key/${part.id}',
        now: now,
        layers: <GlossParticleLayer>[
          for (final GlossParticleLayer layer in of(_ofPart.contains))
            if (layer.target.component == null ||
                layer.target.component == part.id.toLowerCase())
              layer,
        ],
        frame: _frameOf(part.box.towards(eyes, part.billboard)),
        targets: (GlossParticleLayer layer) =>
            partTargets(part, layer, place.scale),
      ),
  ];
}

const Set<String> _ofPart = <String>{'component', 'text', 'line', 'span'};

/// The plugin takes the left hand of the viewer for the right of a menu, so
/// the rectangles of its letters are mirrored there.
ParticleFrame _frameOf(MenuPlane plane) => ParticleFrame(
  origin: _vec(plane.center),
  right: _vec(-plane.right),
  up: _vec(plane.up),
  back: _vec(-plane.normal),
);

Vec3 _vec(Vector3 v) => Vec3(v.x, v.y, v.z);

/// The box around all [parts], in the directions of the first one.
(ParticleFrame, GlossParticleRect)? projectionOf(
  List<MenuPart> parts,
  Vector3 eyes,
) {
  if (parts.isEmpty) return null;
  final MenuPlane first = parts.first.box.towards(eyes, parts.first.billboard);
  Vector3 low = const Vector3(
    double.infinity,
    double.infinity,
    double.infinity,
  );
  Vector3 high = -low;
  for (final MenuPart part in parts) {
    final Vector3 from = part.box.center - first.center;
    final double x = -from.dot(first.right), y = from.dot(first.up);
    final double z = -from.dot(first.normal);
    final double w = part.item.box.w / 2, h = part.item.box.h / 2;
    low = Vector3(
      math.min(low.x, x - w),
      math.min(low.y, y - h),
      math.min(low.z, z),
    );
    high = Vector3(
      math.max(high.x, x + w),
      math.max(high.y, y + h),
      math.max(high.z, z),
    );
  }
  final Vector3 middle = (low + high) * .5, size = high - low;
  return (
    _frameOf(first),
    GlossParticleRect(
      x: middle.x,
      y: middle.y,
      z: middle.z,
      width: size.x,
      height: size.y,
      depth: size.z,
    ),
  );
}

/// The rectangles of [layer] on one component, from the middle of its box.
List<GlossParticleRect> partTargets(
  MenuPart part,
  GlossParticleLayer layer,
  double scale,
) {
  if (layer.target.scope == 'component') {
    return <GlossParticleRect>[
      GlossParticleRect(
        x: 0,
        y: 0,
        z: 0,
        width: part.item.box.w,
        height: part.item.box.h,
        depth: 0,
      ),
    ];
  }
  final McTextResult? text = part.item.text;
  if (text == null) return const <GlossParticleRect>[];
  final GlossParticleTextRendered letters = particleLetters(
    text.renderedText,
    text.particleSpans,
  );
  switch (layer.target.scope) {
    case 'text':
      return <GlossParticleRect>[glossParticleTextBounds(letters.text, scale)];
    case 'line':
      final int at = (layer.target.line ?? 0) - 1;
      final List<GlossParticleRect> lines = glossParticleLineBounds(
        letters.text,
        scale,
      );
      return at < 0 || at >= lines.length
          ? const <GlossParticleRect>[]
          : <GlossParticleRect>[lines[at]];
    default:
      return glossParticleSpanBounds(
        letters,
        layer.target.name ?? '',
        scale,
        perLetter: const <String>{
          'letterBounds',
          'glyphOutline',
          'glyphFill',
        }.contains(layer.geometry.type),
      );
  }
}
