import 'dart:math' as math;
import 'dart:typed_data';

import '../math/matrix4.dart';
import '../math/vector3.dart';
import 'draws.dart';

/// The world as one canvas sees it.
final class ViewSpace {
  ViewSpace(this.matrix, this.width, this.height) {
    final Float64List m = matrix.storage;
    int at = 0;
    for (int axis = 0; axis < 3; axis++) {
      for (final double side in const <double>[1, -1]) {
        for (int c = 0; c < 4; c++) {
          _planes[at++] = m[c * 4 + 3] + side * m[c * 4 + axis];
        }
      }
    }
  }

  final Matrix4 matrix;
  final double width;
  final double height;
  final Float64List _planes = Float64List(24);

  bool sees(Bounds3 box) {
    final Vector3 low = box.min, high = box.max;
    for (int i = 0; i < 24; i += 4) {
      final double a = _planes[i], b = _planes[i + 1], c = _planes[i + 2];
      final double most =
          a * (a > 0 ? high.x : low.x) +
          b * (b > 0 ? high.y : low.y) +
          c * (c > 0 ? high.z : low.z) +
          _planes[i + 3];
      if (most < 0) return false;
    }
    return true;
  }

  /// Null behind the eye.
  ScreenPoint? locate(Vector3 place) {
    final (double x, double y, _, double w) = matrix.project(place);
    if (w <= 1e-4) return null;
    return ScreenPoint((x / w + 1) / 2 * width, (1 - y / w) / 2 * height);
  }

  List<ScreenPoint>? locateAll(Iterable<Vector3> places) {
    final List<ScreenPoint> out = <ScreenPoint>[];
    for (final Vector3 place in places) {
      final ScreenPoint? point = locate(place);
      if (point == null) return null;
      out.add(point);
    }
    return out;
  }

  /// The upright rectangle around a box.
  List<ScreenPoint>? frameOf(Bounds3 box) {
    final List<ScreenPoint>? points = locateAll(box.corners);
    if (points == null) return null;
    double left = double.infinity, top = double.infinity;
    double right = double.negativeInfinity, bottom = double.negativeInfinity;
    for (final ScreenPoint point in points) {
      left = math.min(left, point.x);
      top = math.min(top, point.y);
      right = math.max(right, point.x);
      bottom = math.max(bottom, point.y);
    }
    return <ScreenPoint>[
      ScreenPoint(left, top),
      ScreenPoint(right, top),
      ScreenPoint(right, bottom),
      ScreenPoint(left, bottom),
    ];
  }
}
