import 'package:block_stage/block_stage.dart';

extension WorldCorners on StageFrame {
  /// The outline of the thing [key] on the canvas. One that is nothing but a
  /// box for presses has the outline of that box.
  List<ScreenPoint>? cornersOf(String key) {
    if (find(key)?.corners case final List<ScreenPoint> corners) return corners;
    return switch (stage[key]) {
      Figure(parts: [], :final Matrix4 place, :final Bounds3 press) =>
        space.frameOf(place.applyBounds(press)),
      _ => null,
    };
  }
}
