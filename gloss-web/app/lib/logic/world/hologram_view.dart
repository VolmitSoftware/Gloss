/// What a viewer sees of a hologram: `HologramPage.java`,
/// `HologramPresentation.java` and the reach of a display.
library;

import 'dart:math' as math;

/// The page that [target] leads to from [current], or null when it names
/// none. `next` and `prev` go around the ends.
String? hologramPage(List<String> pages, String? current, String? target) {
  final String wanted = target?.trim() ?? '';
  if (pages.isEmpty || wanted.isEmpty) return null;
  final int at = current == null ? 0 : math.max(0, pages.indexOf(current));
  return switch (wanted.toLowerCase()) {
    'next' => pages[(at + 1) % pages.length],
    'prev' => pages[(at - 1) % pages.length],
    _ => pages.contains(wanted) ? wanted : null,
  };
}

/// The client multiplies this with 64 blocks.
double displayViewRange(double blocks) => blocks / 64;

/// Size, turn and opacity of a display after the limits of the plugin.
final class DisplayPose {
  DisplayPose({
    double scaleX = 1,
    double scaleY = 1,
    double scaleZ = 1,
    double turnX = 0,
    double turnY = 0,
    double turnZ = 0,
    double opacity = 1,
  }) : scaleX = _within(scaleX, 16),
       scaleY = _within(scaleY, 16),
       scaleZ = _within(scaleZ, 16),
       turnX = _turn(turnX),
       turnY = _turn(turnY),
       turnZ = _turn(turnZ),
       opacity = _within(opacity, 1);

  final double scaleX, scaleY, scaleZ;

  /// Degrees from 0 to 360.
  final double turnX, turnY, turnZ;
  final double opacity;

  static double _within(double value, double most) =>
      value.isFinite ? math.max(0, math.min(most, value)) : 1;

  static double _turn(double value) => value.isFinite ? value % 360 : 0;
}
