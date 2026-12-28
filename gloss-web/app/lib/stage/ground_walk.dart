import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../mc/rigs/mc_poses.dart' show McWalk;

/// The way of a player who is sent over the ground during a run. Every moment
/// follows from its tick.
final class GroundWalk {
  const GroundWalk(this.home, [this._legs = const <_Leg>[]]);

  final Vector3 home;
  final List<_Leg> _legs;

  /// Blocks per tick of a player who walks.
  static const double speed = 4.317 / 20;

  /// Within so many ticks he has turned to where he goes.
  static const double _turns = 4;

  /// Goes to [to] at [tick], from wherever he is then.
  GroundWalk sent(double tick, Vector3 to) {
    final GroundStep now = at(tick);
    return GroundWalk(home, <_Leg>[
      for (final _Leg leg in _legs)
        if (leg.since < tick) leg,
      (since: tick, from: now.feet, to: to, yaw: now.yaw),
    ]);
  }

  GroundStep at(double tick) {
    final _Leg? leg = _legs.where((_Leg leg) => leg.since <= tick).lastOrNull;
    if (leg == null) return (feet: home, yaw: 0, walk: null);
    final Vector3 way = leg.to - leg.from;
    final double far = way.length;
    if (far == 0) return (feet: leg.to, yaw: leg.yaw, walk: null);
    final double since = tick - leg.since, ends = far / speed;
    final double after = math.atan2(-way.x, way.z) * 180 / math.pi;
    final double turn = (after - leg.yaw + 540) % 360 - 180;
    return (
      feet: since >= ends ? leg.to : leg.from + way * (since / ends),
      yaw: leg.yaw + turn * math.min(1, since / _turns),
      walk: McWalk.after(since, speed: speed, ends: ends),
    );
  }

  /// When he stands still again.
  double get ends => switch (_legs.lastOrNull) {
    final _Leg leg => leg.since + (leg.to - leg.from).length / speed,
    null => 0,
  };
}

typedef _Leg = ({double since, Vector3 from, Vector3 to, double yaw});

/// Where he is, which way he looks, and how his legs swing. Null for a player
/// who has not walked.
typedef GroundStep = ({Vector3 feet, double yaw, McWalk? walk});
