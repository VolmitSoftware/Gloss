import 'dart:math' as math;

/// Follows a value the way a camera should: quick to start, never past the
/// goal. The same path comes out however the time is cut into frames.
final class Spring {
  Spring(this.value) : goal = value;

  /// Two over the 120 ms it takes to cover most of a step.
  static const double stiffness = 2 / 0.12;

  double value;
  double goal;
  double speed = 0;

  bool rests(double tolerance) =>
      (value - goal).abs() <= tolerance && speed.abs() <= tolerance * stiffness;

  void jump(double to) {
    value = to;
    goal = to;
    speed = 0;
  }

  /// Moves the whole way it is on.
  void shift(double by) {
    value += by;
    goal += by;
  }

  void advance(double seconds, double tolerance) {
    final double away = value - goal;
    final double pull = speed + stiffness * away;
    final double decay = math.exp(-stiffness * seconds);
    value = goal + (away + pull * seconds) * decay;
    speed = (speed - stiffness * pull * seconds) * decay;
    if (rests(tolerance)) jump(goal);
  }
}

double clampDouble(double value, double low, double high) =>
    value < low ? low : (value > high ? high : value);

double lerpDouble(double from, double to, double t) => from + (to - from) * t;

double smoothstep(double from, double to, double value) {
  final double t = clampDouble((value - from) / (to - from), 0, 1);
  return t * t * (3 - 2 * t);
}
