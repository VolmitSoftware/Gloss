import 'dart:math' as math;

import '../../mc/scene/mc_math.dart';

enum EdgeSide { up, down, left, right }

/// Where the arrow of a marker outside the picture stands, a port of
/// `EdgeIndicatorMath`.
///
/// The server cannot ask a client for its picture and takes one of 16:9 with a
/// field of view of 70 degrees. In it, -1 is left and below, 1 right and above.
final class EdgeArrow {
  const EdgeArrow._(this.inside, this.x, this.y, this.side);

  /// For eyes that look at [yaw] and [pitch] in degrees, with [toMarker] from
  /// the eyes to the marker.
  factory EdgeArrow(double yaw, double pitch, McVec3 toMarker, double margin) {
    final double length = toMarker.length;
    if (length < _nothing) return const EdgeArrow._(true, 0, 0, EdgeSide.up);
    final _Axes axes = _Axes(yaw, pitch);
    final McVec3 way = toMarker * (1 / length);
    final double ahead = way.dot(axes.forward);
    final double side = way.dot(axes.right);
    final double above = way.dot(axes.up);
    if (ahead <= _nothing) {
      return side.abs() < _nothing && above.abs() < _nothing
          ? EdgeArrow._atEdge(0, -1, margin)
          : EdgeArrow._atEdge(side, above, margin);
    }
    final double x = side / ahead / _wide;
    final double y = above / ahead / _high;
    return x.abs() <= 1 && y.abs() <= 1
        ? EdgeArrow._(true, x, y, _sideOf(x, y))
        : EdgeArrow._atEdge(x, y, margin);
  }

  factory EdgeArrow._atEdge(double x, double y, double margin) {
    final double factor = margin.clamp(0, 1) / math.max(x.abs(), y.abs());
    return EdgeArrow._(false, x * factor, y * factor, _sideOf(x, y));
  }

  /// Whether the marker itself is in the picture.
  final bool inside;
  final double x;
  final double y;
  final EdgeSide side;

  /// Blocks before the eyes in which the server puts the arrow.
  static const double plane = 2.5;

  /// From the eyes to the arrow, in blocks.
  McVec3 offset(double yaw, double pitch) {
    final _Axes axes = _Axes(yaw, pitch);
    return (axes.forward + axes.right * (x * _wide) + axes.up * (y * _high)) *
        plane;
  }

  static EdgeSide _sideOf(double x, double y) => x.abs() >= y.abs()
      ? (x >= 0 ? EdgeSide.right : EdgeSide.left)
      : (y >= 0 ? EdgeSide.up : EdgeSide.down);

  static const double _nothing = 1e-9;
  static final double _high = math.tan(35 * math.pi / 180);
  static final double _wide = _high * 16 / 9;
}

final class _Axes {
  factory _Axes(double yaw, double pitch) {
    final double turn = yaw * math.pi / 180;
    final double tilt = pitch * math.pi / 180;
    final McVec3 forward = McVec3(
      -math.sin(turn) * math.cos(tilt),
      -math.sin(tilt),
      math.cos(turn) * math.cos(tilt),
    );
    final McVec3 right = McVec3(-math.cos(turn), 0, -math.sin(turn));
    return _Axes._(forward, right, right.cross(forward));
  }

  const _Axes._(this.forward, this.right, this.up);

  final McVec3 forward;
  final McVec3 right;
  final McVec3 up;
}
