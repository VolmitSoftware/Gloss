import 'dart:math' as math;

import '../../model/gloss_real_drops.dart';
import '../real_drop_model.dart';

enum DropAnimationPhase {
  airborne,
  rebounding,
  rolling,
  settling,
  settled,
  submerged,
}

/// What a poll of the server reads off the item.
final class DropPollInput {
  const DropPollInput({
    required this.ticks,
    required this.supported,
    this.submerged = false,
    this.bounced = false,
    this.deltaX = 0,
    this.deltaZ = 0,
    this.velocityX = 0,
    this.velocityY = 0,
    this.velocityZ = 0,
    this.impactSpeed = 0,
  });

  /// `RealDropAnimationInput.of`. [wasSupported] and [lastVelocityY] are what
  /// the poll before saw.
  factory DropPollInput.of({
    required int ticks,
    required bool onGround,
    required bool wasSupported,
    required bool inWater,
    required bool bounced,
    required double movedX,
    required double movedZ,
    required double velocityX,
    required double velocityY,
    required double velocityZ,
    required double lastVelocityY,
  }) => DropPollInput(
    ticks: ticks,
    supported: onGround && !bounced,
    submerged: inWater,
    bounced: bounced,
    deltaX: wasSupported ? movedX : 0,
    deltaZ: wasSupported ? movedZ : 0,
    velocityX: velocityX,
    velocityY: velocityY,
    velocityZ: velocityZ,
    impactSpeed: onGround && !wasSupported ? math.max(0, -lastVelocityY) : 0,
  );

  /// Since the poll before.
  final int ticks;
  final bool supported;
  final bool submerged;
  final bool bounced;

  /// Moved along the ground since the poll before.
  final double deltaX, deltaZ;
  final double velocityX, velocityY, velocityZ;
  final double impactSpeed;

  double get sideways =>
      math.sqrt(velocityX * velocityX + velocityZ * velocityZ);

  double get speed => math.sqrt(
    velocityX * velocityX + velocityY * velocityY + velocityZ * velocityZ,
  );
}

/// `RealDropAnimationEngine`: turns, rolls and settles one dropped item.
final class DropEngine {
  DropEngine(
    this._look,
    this._kind, {
    required this.spin,
    required this._landing,
  }) : rotation = realDropBaseRotation(_kind);

  final GlossRealDropPresentation _look;
  final DropModelKind _kind;

  /// Where a sprite, or a block with a fixed landing mode, comes to rest.
  final DropRotation _landing;

  /// In degrees per second.
  DropAngles spin;

  DropRotation rotation;
  DropAnimationPhase phase = DropAnimationPhase.airborne;
  int phaseTicks = 0;
  double impactSpeed = 0;
  int _stable = 0;

  /// Whether the last poll changed how the item lies, so whether the server
  /// sends a new pose.
  bool turned = true;

  bool get settled => phase == DropAnimationPhase.settled;

  /// Ticks until the next poll.
  int get pollDelay => settled
      ? _look.limits.settledPollIntervalTicks
      : _look.limits.updateIntervalTicks;

  /// Ticks over which the client moves to the new pose.
  int get interpolation => settled
      ? _look.landing.transitionTicks
      : _look.limits.updateIntervalTicks;

  void advance(DropPollInput input) {
    turned = false;
    if (input.bounced) impactSpeed = input.impactSpeed;
    final DropAnimationPhase next;
    if (input.submerged) {
      _tumble(input, _look.motion.submergedSpinMultiplier);
      _stable = 0;
      next = DropAnimationPhase.submerged;
    } else if (!input.supported) {
      _tumble(input, 1);
      _stable = 0;
      next = input.bounced
          ? DropAnimationPhase.rebounding
          : DropAnimationPhase.airborne;
    } else {
      final bool aligned = _rest(input);
      if (input.sideways * input.sideways > 1e-6) {
        _stable = 0;
        next = DropAnimationPhase.rolling;
      } else if (!aligned) {
        _stable = 0;
        next = DropAnimationPhase.settling;
      } else {
        _stable += input.ticks;
        next = _stable >= math.max(input.ticks, _look.landing.settleDelayTicks)
            ? DropAnimationPhase.settled
            : DropAnimationPhase.settling;
      }
    }
    phaseTicks = phase == next ? phaseTicks + input.ticks : 0;
    turned |= phase != next;
    phase = next;
  }

  void _tumble(DropPollInput input, double medium) {
    if (!_look.motion.tumble) return;
    final double angle =
        input.ticks /
        20 *
        (1 + math.min(4, input.speed * _look.motion.velocityInfluence)) *
        medium *
        _radians;
    rotation = rotation
        .rotateX(spin.x * angle)
        .rotateY(spin.y * angle)
        .rotateZ(spin.z * angle);
    turned = true;
  }

  /// Turns the item on the ground. Returns whether it lies as it has to.
  bool _rest(DropPollInput input) {
    final double scale = realDropScale(_kind, _look.scale);
    if (_kind != DropModelKind.flat &&
        _look.landing.mode.toUpperCase() == 'NATURAL') {
      final ({DropRotation rotation, bool aligned}) roll =
          realDropGroundedBlockRotation(
            rotation,
            _look.landing,
            deltaX: input.deltaX,
            deltaZ: input.deltaZ,
            sideways: input.sideways,
            scale: scale,
            roll: _look.motion.groundRollMultiplier,
          );
      _turnTo(roll.rotation);
      return roll.aligned;
    }
    final DropRotation target = _kind == DropModelKind.flat
        ? realDropBroadFaceAlignedRotation(rotation)
        : _landing;
    if (rotation.difference(target) <=
        _look.landing.alignmentDegrees * _radians) {
      _turnTo(target);
      return true;
    }
    rotation = rotation.slerp(
      target,
      realDropPull(_look.landing, input.sideways, scale),
    );
    turned = true;
    return false;
  }

  void _turnTo(DropRotation target) {
    turned |= rotation.difference(target) > .0028;
    rotation = target;
  }

  static const double _radians = math.pi / 180;
}
