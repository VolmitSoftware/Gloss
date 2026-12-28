import 'dart:math' as math;

import '../../mc/scene/mc_math.dart';

/// `BeamMath.trailPoints`: the places of the particles between a viewer and a
/// marker, [spacing] blocks apart, [most] of them at the most.
List<McVec3> trailPoints(McVec3 from, McVec3 to, double spacing, int most) {
  final McVec3 way = to - from;
  final double length = way.length;
  if (length < 1e-9) return <McVec3>[from];
  final int steps = math.max(1, (length / math.max(.05, spacing)).ceil());
  return <McVec3>[
    for (int i = 0; i < math.min(math.max(1, most), steps + 1); i++)
      from + way * (i / steps),
  ];
}

/// Whether a viewer went far enough from [sampled] for a new trail.
bool trailMoves(McVec3? sampled, McVec3 now) =>
    sampled == null || (now - sampled).length > 2;

/// `BeamMath.beamBetween`: a block of the size 1, stretched and turned until it
/// reaches from [from] to [to].
final class BeamPlace {
  BeamPlace(McVec3 from, McVec3 to)
    : middle = (from + to) * .5,
      length = (to - from).length,
      _way = (to - from).normalized;

  final McVec3 middle;
  final double length;
  final McVec3 _way;

  /// Around the axis up, then around the one to the side, in radians.
  double get yaw => length < 1e-9 ? 0 : math.atan2(_way.x, _way.z);
  double get pitch => length < 1e-9 ? 0 : -math.asin(_way.y.clamp(-1.0, 1.0));
}
