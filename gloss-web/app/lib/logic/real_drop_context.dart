/// What a script of a drop is evaluated with, and the samples that check it.
library;

import 'dart:math' as math;

import 'real_drop_model.dart';

/// Everything one evaluation reads. The plugin's `RealDropScriptContext`, with
/// the same units: `t` in seconds, `age` in ticks, velocities in blocks per
/// tick, `height` in blocks, light levels 0-15, `random` in `[0, 1)`.
final class RealDropScriptContext {
  const RealDropScriptContext({
    required this.t,
    required this.age,
    required this.index,
    required this.count,
    required this.amount,
    required this.onGround,
    required this.settled,
    this.phase = 'AIRBORNE',
    this.stateTime = 0,
    this.impactSpeed = 0,
    required this.inWater,
    required this.inLava,
    required this.bounces,
    required this.velocityX,
    required this.velocityY,
    required this.velocityZ,
    required this.height,
    required this.blockLight,
    required this.skyLight,
    required this.random,
    required this.material,
    required this.kind,
  });

  final double t;
  final int age;
  final int index;
  final int count;
  final int amount;
  final bool onGround;
  final bool settled;
  final String phase;
  final double stateTime;
  final double impactSpeed;
  final bool inWater;
  final bool inLava;
  final int bounces;
  final double velocityX;
  final double velocityY;
  final double velocityZ;
  final double height;
  final int blockLight;
  final int skyLight;
  final double random;

  /// Upper case, no namespace, as `Material.name()` spells it.
  final String material;

  final DropModelKind kind;

  double get speed => math.sqrt(
    velocityX * velocityX + velocityY * velocityY + velocityZ * velocityZ,
  );
}

/// The four synthetic contexts the server type-checks every expression
/// against, verbatim from `RealDropScriptPlan.validateSamples`.
///
/// They span airborne, grounded, settled-in-water and airborne-in-lava with a
/// mix of materials and shape families, which is what catches a division by
/// zero that only happens when `speed` is 0 before the document is accepted
/// rather than a tick later.
const List<RealDropScriptContext> realDropScriptSampleContexts =
    <RealDropScriptContext>[
      RealDropScriptContext(
        t: 0,
        age: 0,
        index: 0,
        count: 1,
        amount: 1,
        onGround: false,
        settled: false,
        inWater: false,
        inLava: false,
        bounces: 0,
        velocityX: 0,
        velocityY: -0.4,
        velocityZ: 0,
        height: 4,
        blockLight: 15,
        skyLight: 15,
        random: 0.25,
        material: 'STONE',
        kind: DropModelKind.block,
      ),
      RealDropScriptContext(
        t: 1.5,
        age: 30,
        index: 1,
        count: 3,
        amount: 32,
        onGround: true,
        settled: false,
        inWater: false,
        inLava: false,
        bounces: 2,
        velocityX: 0.12,
        velocityY: 0,
        velocityZ: -0.08,
        height: 0,
        blockLight: 7,
        skyLight: 0,
        random: 0.75,
        material: 'TORCH',
        kind: DropModelKind.flat,
      ),
      RealDropScriptContext(
        t: 9,
        age: 180,
        index: 2,
        count: 3,
        amount: 64,
        onGround: true,
        settled: true,
        inWater: true,
        inLava: false,
        bounces: 3,
        velocityX: 0,
        velocityY: 0,
        velocityZ: 0,
        height: 0.5,
        blockLight: 0,
        skyLight: 4,
        random: 0.5,
        material: 'OAK_SLAB',
        kind: DropModelKind.thin,
      ),
      RealDropScriptContext(
        t: 45,
        age: 900,
        index: 0,
        count: 2,
        amount: 8,
        onGround: false,
        settled: false,
        inWater: false,
        inLava: true,
        bounces: 11,
        velocityX: -0.3,
        velocityY: 0.6,
        velocityZ: 0.3,
        height: 12,
        blockLight: 15,
        skyLight: 15,
        random: 0.99,
        material: 'DIAMOND',
        kind: DropModelKind.flat,
      ),
    ];
