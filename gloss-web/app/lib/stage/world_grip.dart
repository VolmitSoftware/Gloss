import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import 'slots.dart';

/// Something in the world that is dragged to change a value.
final class WorldGrip {
  const WorldGrip({
    required this.onDrag,
    this.onStart,
    this.onEnd,
    this.cursor = StageCursor.grab,
  });

  /// Writes the value for the place that [ray] meets. It goes through the
  /// thing itself, however far beside it the drag began. [shift] is the key.
  final void Function(Ray3 ray, bool shift) onDrag;

  /// Hears where the drag began before the first [onDrag], for a thing that is
  /// large enough to be taken hold of anywhere.
  final void Function(Ray3 ray)? onStart;

  /// The drag is over. When it was given up, the document has its old value
  /// back already.
  final void Function()? onEnd;

  /// Over it, and while it is held when it says a direction.
  final StageCursor cursor;

  StageCursor get held =>
      cursor == StageCursor.grab ? StageCursor.grabbing : cursor;
}

/// The grip under a place on the canvas.
final class GripFound {
  const GripFound(this.key, this.grip, this.x, this.y);

  /// The key of its thing.
  final String key;
  final WorldGrip grip;

  /// From the pointer to the thing, in pixels of the page.
  final double x, y;

  /// A thing is thin, so the room around it counts as well.
  static const double _near = 12, _nearFinger = 24;

  /// The nearest of [grips] in the picture [seen].
  static GripFound? at(
    StageFrame seen,
    Map<String, WorldGrip> grips,
    StagePoint at,
  ) {
    GripFound? found;
    double nearest = at.touch ? _nearFinger : _near;
    for (final MapEntry<String, WorldGrip> it in grips.entries) {
      final ({double x, double y})? way = _way(seen, it.key, at.x, at.y);
      if (way == null) continue;
      final double far = math.sqrt(way.x * way.x + way.y * way.y);
      if (far > nearest || found != null && far == nearest) continue;
      nearest = far;
      found = GripFound(it.key, it.value, way.x, way.y);
    }
    return found;
  }

  static ({double x, double y})? _way(
    StageFrame seen,
    String key,
    double x,
    double y,
  ) {
    final Drawn? drawn = seen.find(key);
    if (drawn == null) return null;
    if (seen.stage[key] case final StageLines lines) {
      return _toLines(seen, lines, x, y);
    }
    final List<ScreenPoint>? corners = drawn.corners;
    if (corners == null || corners.isEmpty) return null;
    double left = double.infinity, top = double.infinity;
    double right = double.negativeInfinity, bottom = double.negativeInfinity;
    for (final ScreenPoint corner in corners) {
      left = math.min(left, corner.x);
      top = math.min(top, corner.y);
      right = math.max(right, corner.x);
      bottom = math.max(bottom, corner.y);
    }
    return (x: x.clamp(left, right) - x, y: y.clamp(top, bottom) - y);
  }

  static ({double x, double y})? _toLines(
    StageFrame seen,
    StageLines lines,
    double x,
    double y,
  ) {
    ({double x, double y})? nearest;
    double least = double.infinity;
    for (int i = 0; i + 5 < lines.ends.length; i += 6) {
      final ScreenPoint? a = seen.locate(_place(lines, i));
      final ScreenPoint? b = seen.locate(_place(lines, i + 3));
      if (a == null || b == null) continue;
      final double alongX = b.x - a.x, alongY = b.y - a.y;
      final double length = alongX * alongX + alongY * alongY;
      final double share = length == 0
          ? 0
          : (((x - a.x) * alongX + (y - a.y) * alongY) / length).clamp(0, 1);
      final double toX = a.x + alongX * share - x;
      final double toY = a.y + alongY * share - y;
      final double far = toX * toX + toY * toY;
      if (far >= least) continue;
      least = far;
      nearest = (x: toX, y: toY);
    }
    return nearest;
  }

  static Vector3 _place(StageLines lines, int at) =>
      Vector3(lines.ends[at], lines.ends[at + 1], lines.ends[at + 2]);
}
