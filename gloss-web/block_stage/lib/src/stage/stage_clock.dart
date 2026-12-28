import 'dart:math' as math;

/// The time of a stage in ticks, 20 to a second. It can stop, run slowly, go
/// back and start over.
final class StageClock {
  StageClock({
    this._ticks = 0,
    this.rate = 1,
    this.plays = true,
    this.end,
    this.loops = true,
  });

  /// 1 is the speed of the game.
  double rate;
  bool plays;

  /// Null goes on for ever.
  double? end;

  /// Starts over at [end] instead of standing there.
  bool loops;

  double _ticks;

  double get ticks => _ticks;

  void seek(double ticks) => _ticks = math.max(0, ticks);

  void advance(double seconds) {
    if (!plays) return;
    final double next = _ticks + seconds * 20 * rate;
    final double? end = this.end;
    if (end == null || next < end) {
      _ticks = next;
    } else if (loops) {
      _ticks = end <= 0 ? 0 : next % end;
    } else {
      _ticks = end;
      plays = false;
    }
  }
}
