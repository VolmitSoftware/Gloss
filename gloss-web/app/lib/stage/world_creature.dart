import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../mc/rigs/mc_poses.dart' show McWalk;
import '../mc/rigs/mc_rigs.dart';
import 'stage_situation.dart';
import 'world_icon.dart';

/// What the server takes a creature to cover, in blocks. One that has no model
/// here counts as a cube.
({double width, double height}) creatureSize(String type) =>
    switch (mcRigForEntityType(type)) {
      'player' => (width: .6, height: 1.8),
      'zombie' => (width: .6, height: 1.95),
      'skeleton' => (width: .6, height: 1.99),
      'creeper' => (width: .6, height: 1.7),
      'pig' => (width: .9, height: .9),
      'cow' => (width: .9, height: 1.4),
      'sheep' => (width: .9, height: 1.3),
      _ => (width: 1, height: 1),
    };

double creatureHeight(String type) => creatureSize(type).height;
double creatureWidth(String type) => creatureSize(type).width;

/// How long a creature is red after a hit, and how long it takes to fall over.
const int hurtTicks = 10, deathTicks = 20;

/// A living creature on its feet at [feet], as the client draws it. A press
/// meets its hit box.
Figure creatureFigure(
  String key,
  String type,
  StageSituation now, {
  required Vector3 feet,
  double yaw = 0,
  double headYaw = 0,
  double headPitch = 0,
  bool sneaks = false,
  bool hurt = false,
  double? dying,
  int? glow,
  String? skin,
  bool pressable = true,
  McWalk? walk,
}) {
  final (:double width, :double height) = creatureSize(type);
  Matrix4 place = Matrix4.placed(feet, yaw: yaw);
  if (dying != null) {
    // It falls quicker the longer it falls (`LivingEntityRenderer`).
    final double fallen = math.min(
      1,
      math.sqrt(math.max(0, (dying - 1) / deathTicks * 1.6)),
    );
    place = place * Matrix4.rotationZ(fallen * 90);
  }
  return Figure(
    key,
    place: place,
    parts: type == 'player' || sneaks || skin != null
        ? now.models.body(
            mcRigForEntityType(type) ?? type,
            age: now.tick,
            headYaw: headYaw,
            headPitch: headPitch,
            sneaks: sneaks,
            skin: skin,
            walk: walk,
          )
        : creatureParts(
            type,
            now,
            headYaw: headYaw,
            headPitch: headPitch,
            walk: walk,
          ),
    press: Bounds3(
      Vector3(-width / 2, 0, -width / 2),
      Vector3(width / 2, sneaks ? 1.5 : height, width / 2),
    ),
    hurt: hurt || dying != null,
    glow: glow,
    shadow: width > .6 ? .7 : .5,
    pressable: pressable,
  );
}
