/// How a body holds itself, from the client's `setupAnim`.
library;

import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import 'mc_rig.dart';

const double _degrees = 180 / math.pi;

/// A creature on its way: `walkAnimationPos` and `walkAnimationSpeed` of the
/// client. Four times the blocks of each tick make the speed, at most 1, and
/// [at] is the sum of the speeds.
final class McWalk {
  const McWalk(this.at, this.speed);

  /// [since] ticks after it set off with [speed] blocks per tick, for a way of
  /// [ends] ticks. The swing goes four tenths of the way to its goal with each
  /// tick, up and down (`WalkAnimationState`).
  factory McWalk.after(
    double since, {
    required double speed,
    required double ends,
  }) {
    final double most = math.min(1, speed * 4);
    final double left = math.pow(.6, math.min(since, ends)).toDouble();
    final double swing = most * (1 - left);
    final double steps = most * (math.min(since, ends) - 1.5 * (1 - left));
    if (since <= ends) return McWalk(steps, swing);
    final double rest = math.pow(.6, since - ends).toDouble();
    return McWalk(steps + swing * 1.5 * (1 - rest), swing * rest);
  }

  final double at, speed;

  /// Degrees that a limb swings by, [wide] at full speed. [other] is the foot
  /// that is back while the first is ahead.
  double swing(double wide, {bool other = false}) =>
      math.cos(at * 0.6662 + (other ? math.pi : 0)) * wide * speed * _degrees;

  @override
  bool operator ==(Object other) =>
      other is McWalk && other.at == at && other.speed == speed;

  @override
  int get hashCode => Object.hash(at, speed);
}

/// Standing, or on the way with [walk]. [age] is in ticks: arms sway a little for as long as it runs.
/// [headYaw] turns the head to its own right, [headPitch] down.
McRigPose mcStandingPose(
  McRig rig, {
  double age = 0,
  double headYaw = 0,
  double headPitch = 0,
  bool sneaks = false,
  McWalk? walk,
}) {
  final Map<String, Vector3> turns = <String, Vector3>{
    if (headYaw != 0 || headPitch != 0) 'head': Vector3(headPitch, headYaw, 0),
  };
  if (rig.partsNamed('right_arm').isEmpty) {
    if (walk != null) {
      final Vector3 near = Vector3(walk.swing(1.4), 0, 0);
      final Vector3 far = Vector3(walk.swing(1.4, other: true), 0, 0);
      turns.addAll(<String, Vector3>{
        'right_hind_leg': near,
        'left_front_leg': near,
        'left_hind_leg': far,
        'right_front_leg': far,
      });
    }
    return McRigPose(turns: turns);
  }
  final double out = (math.cos(age * 0.09) * 0.05 + 0.05) * _degrees;
  final double fore = math.sin(age * 0.067) * 0.05 * _degrees;
  // A zombie reaches out, and more so when it attacks, which it does not here.
  final bool reaches = rig.id == 'zombie';
  final double arm = reaches ? -80 : (sneaks ? 0.4 * _degrees : 0);
  final double ahead = reaches ? 0 : walk?.swing(1) ?? 0;
  final double inwards = reaches ? 0.1 * _degrees : 0;
  // Legs would share a plane otherwise and flicker.
  const double apart = 0.005 * _degrees;
  turns.addAll(<String, Vector3>{
    'right_arm': Vector3(arm + fore - ahead, -inwards, out),
    'left_arm': Vector3(arm - fore + ahead, inwards, -out),
    'right_leg': Vector3(walk?.swing(1.4) ?? 0, apart, apart),
    'left_leg': Vector3(walk?.swing(1.4, other: true) ?? 0, -apart, -apart),
    if (sneaks) 'body': const Vector3(0.5 * _degrees, 0, 0),
  });
  if (!sneaks) return McRigPose(turns: turns);
  return McRigPose(
    turns: turns,
    shifts: const <String, Vector3>{
      'head': Vector3(0, 4.2, 0),
      'body': Vector3(0, 3.2, 0),
      'right_arm': Vector3(0, 3.2, 0),
      'left_arm': Vector3(0, 3.2, 0),
      'right_leg': Vector3(0, 0, 4),
      'left_leg': Vector3(0, 0, 4),
    },
  );
}
