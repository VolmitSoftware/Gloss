import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../config/showcase_flavor.dart' show ShowcaseDrop;
import '../../logic/gloss_particle_preview.dart';
import '../../logic/gloss_text.dart';
import '../../logic/real_drop_model.dart';
import '../../logic/real_drop_stage.dart';
import '../../mc/assets/mc_display_pose.dart';
import '../../model/gloss_real_drops.dart';
import '../../model/particle_layer.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_icon.dart';
import '../../stage/world_particles.dart';
import '../../stage/world_steps.dart' show temporaryTicks;
import '../../stage/world_text.dart';

/// One dropped stack at [frame] of its way, thrown from [feet] towards [yaw].
///
/// The models are called `<key>-<n>`, the label `<key>-label`.
List<StageThing> dropThings(
  GlossRealDropPresentation look,
  StageSituation now,
  ShowcaseDrop drop,
  DropStageFrame frame, {
  required Vector3 feet,
  double yaw = -90,
  String key = 'drop',
}) {
  final Matrix4 thrown = Matrix4.placed(feet, yaw: yaw);
  final List<FigurePart> parts = _partsOf(now, drop, frame.modelKind);
  final Vector3 item = thrown.apply(Vector3(0, frame.carrierY, frame.carrierZ));
  final StageLight? light = frame.lightLevel <= 0
      ? null
      : StageLight(frame.lightLevel.toDouble(), frame.lightLevel.toDouble());
  return <StageThing>[
    if (now.tier != DistanceTier.culled)
      for (final DropStageVisual visual in frame.visuals)
        if (visual.visible)
          Figure(
            '$key-${visual.index}',
            place: thrown * _poseOf(visual, frame),
            parts: parts,
            glow: visual.glowArgb == 0 ? null : visual.glowArgb & 0xFFFFFF,
            light: light,
          ),
    ..._label(look, now, frame, item, key),
    ...particlesOf(
      key,
      now: now,
      layers: <GlossParticleLayer>[
        for (final GlossParticleLayer layer in look.particleLayers)
          if (!_ofLabel(layer)) layer,
      ],
      frame: displayFrame(item, billboard: Billboard.center, eye: now.eye),
      targets: (GlossParticleLayer layer) => _around(look, now, frame, layer),
    ),
  ];
}

/// Whatever is a block of the game is a block display, everything else an item
/// display that lies as in an item frame (`RealDropService.spawnVisual`).
List<FigurePart> _partsOf(
  StageSituation now,
  ShowcaseDrop drop,
  DropModelKind kind,
) {
  final List<FigurePart> parts = kind == DropModelKind.flat
      ? now.models.item(drop.material, pose: McDisplayPose.fixed)
      : now.models.block(drop.material);
  if (parts.isNotEmpty || now.models.index == null) return parts;
  // The pack has no shape for some things, such as chests and banners.
  final String? picture = now.catalogs.textureFor(drop.material);
  return picture == null
      ? now.models.item('barrier', pose: McDisplayPose.fixed)
      : pictureParts(picture, 1, 1);
}

/// From the feet of the one who throws, who looks along the z axis.
Matrix4 _poseOf(DropStageVisual visual, DropStageFrame frame) {
  final List<double> r = visual.rotation.m;
  return Matrix4.translation(
        Vector3(visual.x, frame.carrierY + visual.y, frame.carrierZ + visual.z),
      ) *
      Matrix4.of(<double>[
        r[0], r[3], r[6], 0, //
        r[1], r[4], r[7], 0, //
        r[2], r[5], r[8], 0, //
        0, 0, 0, 1, //
      ]) *
      Matrix4.scale(
        visual.scale * visual.scaleX,
        visual.scale * visual.scaleY,
        visual.scale * visual.scaleZ,
      );
}

List<GlossLineRender> dropLabelLines(
  GlossRealDropLabels labels,
  StageSituation now,
  String label,
) => glossDisplayLines(
  now.text
      .every(labels.refresh.contentTicks ?? temporaryTicks)
      .line(label, rich: true),
);

List<StageThing> _label(
  GlossRealDropPresentation look,
  StageSituation now,
  DropStageFrame frame,
  Vector3 item,
  String key,
) {
  final GlossRealDropLabels labels = look.labels;
  if (!labels.enabled ||
      now.tier == DistanceTier.culled ||
      !now.text.shows(labels.show)) {
    return const <StageThing>[];
  }
  final Vector3 place = item + Vector3(0, frame.labelY, 0);
  final List<GlossLineRender> lines = dropLabelLines(labels, now, frame.label);
  return <StageThing>[
    ...textDisplay(
      '$key-label',
      place: place,
      rows: rowsOf(lines),
      style: labels.style,
      box: now.tier == DistanceTier.full ? labels.box : null,
    ),
    ...particlesOf(
      '$key-label',
      now: now,
      layers: <GlossParticleLayer>[
        for (final GlossParticleLayer layer in look.particleLayers)
          if (_ofLabel(layer)) layer,
      ],
      frame: displayFrame(
        place,
        billboard: billboardOf(labels.style.billboard),
        eye: now.eye,
      ),
      targets: ParticleText(
        particleTextOf(lines),
        labels.style,
        stands: false,
      ).targets,
    ),
  ];
}

const Set<String> _labelScopes = <String>{'label', 'text', 'line', 'span'};

bool _ofLabel(GlossParticleLayer layer) =>
    _labelScopes.contains(layer.target.scope);

/// `RealDropService.realDropTargets` for what is not about the label.
List<GlossParticleRect> _around(
  GlossRealDropPresentation look,
  StageSituation now,
  DropStageFrame frame,
  GlossParticleLayer layer,
) {
  final double edge = math.max(
    look.scale.defaultScale,
    math.max(look.scale.flatItems, look.scale.thinBlocks),
  );
  switch (layer.target.scope) {
    case 'model':
      return <GlossParticleRect>[
        GlossParticleRect(
          x: 0,
          y: edge / 2,
          z: 0,
          width: edge,
          height: edge,
          depth: edge,
        ),
      ];
    case 'projection':
      final bool labelled = look.labels.enabled;
      final double height = labelled
          ? look.labels.yOffset + look.labels.style.scaleY * .26
          : 0;
      return <GlossParticleRect>[
        GlossParticleRect(
          x: 0,
          y: height / 2,
          z: 0,
          width: math.max(
            edge,
            labelled
                ? glossParticleTextBounds(
                    particleTextOf(
                      dropLabelLines(look.labels, now, frame.label),
                    ).text,
                    look.labels.style.scaleX,
                  ).width
                : 0,
          ),
          height: math.max(edge, height),
          depth: edge,
        ),
      ];
  }
  return const <GlossParticleRect>[];
}
