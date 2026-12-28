import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../../logic/damage_indicator_preview.dart';
import '../../logic/gloss_text.dart';
import '../../model/gloss_damage_indicators.dart';
import '../../stage/stage_situation.dart';
import '../../stage/world_particles.dart';
import '../../stage/world_steps.dart';
import '../../stage/world_text.dart';

/// One number that a creature gets, by a hit or by healing.
final class DamageNumber {
  const DamageNumber({
    required this.tick,
    required this.amount,
    required this.look,
    required this.feet,
    this.seed = 1,
    this.names = sampleDamageNames,
  });

  /// When it appears, in the time of the stage.
  final double tick;
  final double amount;
  final GlossDamageIndicatorPresentation look;

  /// Where the creature stood then (`DamageIndicatorsService.spawn`).
  final Vector3 feet;

  /// Decides the side it flies to.
  final int seed;

  /// What stands for the tokens of its cause and of the two.
  final Map<String, String> names;
}

typedef _Moment = ({Vector3 place, double scale, double turn});

/// A number on its way, or nothing before and after it.
List<StageThing> damageThings(
  GlossDamageIndicatorsDoc doc,
  StageSituation now,
  DamageNumber number, {
  String key = 'number',
}) {
  final double age = now.tick - number.tick;
  final int lifetime = doc.limits.lifetimeMs;
  if (age < 0 ||
      age * 50 >= lifetime ||
      now.distance > doc.limits.viewRange ||
      now.tier == DistanceTier.culled) {
    return const <StageThing>[];
  }
  final GlossDamageIndicatorPresentation look = number.look;
  final int pace = math.max(1, look.refresh.motionTicks ?? temporaryTicks);
  final _Moment at = stepped<_Moment>(
    age,
    (double told) => _momentOf(doc, number, told),
    (_Moment from, _Moment to, double part) => (
      place: from.place + (to.place - from.place) * part,
      scale: from.scale + (to.scale - from.scale) * part,
      turn: from.turn + (to.turn - from.turn) * part,
    ),
    every: pace,
  );
  final List<GlossLineRender> lines = glossDisplayLines(
    now.text
        .every(look.refresh.contentTicks ?? temporaryTicks)
        .line(
          renderDamageIndicatorText(
            look,
            number.amount,
            doc.limits.decimals,
            names: number.names,
          ),
          rich: true,
        ),
  );
  final DisplayPose pose = poseOf(
    at.scale,
    turnZ: at.turn,
    opacity: _frameOf(doc, number, toldAt(age, every: pace)).opacity,
  );
  final double range = math.min(
    clientViewRange,
    doc.limits.viewRange.toDouble(),
  );
  return <StageThing>[
    ...textDisplay(
      key,
      place: at.place,
      rows: rowsOf(lines),
      style: look.style,
      box: now.tier == DistanceTier.full ? look.box : null,
      pose: pose,
      range: range,
      pressable: false,
    ),
    ...particlesOf(
      key,
      now: now,
      layers: look.particleLayers,
      frame: displayFrame(
        at.place,
        billboard: billboardOf(look.style.billboard),
        eye: now.eye,
        turn: pose.turn,
      ),
      targets: ParticleText(
        particleTextOf(lines),
        look.style,
        scale: at.scale,
      ).targets,
    ),
  ];
}

DamageIndicatorPreviewFrame _frameOf(
  GlossDamageIndicatorsDoc doc,
  DamageNumber number,
  double age,
) => resolveDamageIndicatorFrame(
  presentation: number.look,
  lifetimeMs: doc.limits.lifetimeMs,
  elapsedMs: (age * 50).round(),
  seed: number.seed,
);

_Moment _momentOf(
  GlossDamageIndicatorsDoc doc,
  DamageNumber number,
  double age,
) {
  final DamageIndicatorPreviewFrame frame = _frameOf(doc, number, age);
  return (
    place: number.feet + Vector3(frame.x, frame.y, frame.z),
    scale: frame.scale,
    turn: frame.rollDegrees,
  );
}

/// The way of a number from its first moment to its last.
List<Vector3> damageWay(GlossDamageIndicatorsDoc doc, DamageNumber number) =>
    <Vector3>[
      for (int ms = 0; ms <= doc.limits.lifetimeMs; ms += 100)
        _momentOf(doc, number, ms / 50).place,
    ];
