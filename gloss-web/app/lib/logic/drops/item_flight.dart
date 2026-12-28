import 'dart:math' as math;

import '../../model/gloss_real_drops.dart';

/// A dropped item over flat ground at height zero, moved the way
/// `ItemEntity.tick` of the 26.4.1 client moves it.
final class ItemFlight {
  ItemFlight({
    required this.x,
    required this.y,
    required this.z,
    required this.vx,
    required this.vy,
    required this.vz,
    this.waterLevel = 0,
  });

  double x, y, z;

  /// In blocks per tick.
  double vx, vy, vz;

  final double waterLevel;
  bool gravity = true;
  bool onGround = false;
  int _ticks = 0;

  bool get inWater => y < waterLevel;

  void tick() {
    _ticks++;
    if (y < waterLevel - _float) {
      vx *= _waterDrag;
      vz *= _waterDrag;
      if (vy < _riseLimit) vy += _rise;
    } else if (gravity) {
      vy -= _gravity;
    }
    final double sideways = vx * vx + vz * vz;
    // A resting item only looks every fourth tick whether it can fall.
    if (onGround && sideways <= 1e-5 && _ticks % 4 != 0) return;
    x += vx;
    z += vz;
    onGround = vy < 0 && y + vy <= 0;
    y = onGround ? 0 : y + vy;
    if (onGround) vy = 0;
    final double drag = onGround ? _air * _friction : _air;
    vx *= drag;
    vy *= _air;
    vz *= drag;
  }

  static const double _gravity = .04;
  static const double _air = .98;
  static const double _friction = .6;
  static const double _waterDrag = .99;
  static const double _float = .1;
  static const double _rise = 5e-4;
  static const double _riseLimit = .06;
}

/// `DropPhysics.step`: what `physics` of a style does to the speed of [item]
/// after [ticks]. Returns whether it bounced.
bool dropPhysicsStep(
  GlossRealDropPhysics physics,
  ItemFlight item, {
  required bool wasOnGround,
  required double lastVelocityY,
  required bool inWater,
  required int ticks,
}) {
  final int interval = math.max(1, ticks);
  if (dropFloats(physics)) {
    item.vy = 0;
  } else if (!item.onGround) {
    item.vy -= ItemFlight._gravity * (physics.gravityMultiplier - 1) * interval;
  }
  if (inWater) {
    item.vy += .02 * math.max(0, physics.waterBuoyancy) * interval;
    if (physics.waterDrag > 0) {
      final double kept = math.pow(1 - physics.waterDrag, interval).toDouble();
      item
        ..vx *= kept
        ..vy *= kept
        ..vz *= kept;
    }
  }
  final bool bounces =
      physics.bounce > 0 &&
      item.onGround &&
      !wasOnGround &&
      lastVelocityY < -.08;
  if (bounces) item.vy = -lastVelocityY * physics.bounce;
  return bounces;
}

bool dropFloats(GlossRealDropPhysics physics) => physics.gravityMultiplier <= 0;

/// An item that turned upward in the air between two polls.
bool dropRebounded({
  required bool onGround,
  required double lastVelocityY,
  required double velocityY,
}) => !onGround && lastVelocityY < -.02 && velocityY > .02;
