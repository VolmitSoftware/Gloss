/// What the flags of the boss bars do to the sky of the client
/// (`GameRenderer.bossOverlayWorldDarkening`): it darkens within 20 ticks and
/// gets light again within 80. The fog of a bar has no way, so whoever draws it
/// only asks the bars.
///
/// ```dart
/// final BossSky sky = BossSky()..follow(true, 100);
/// sky.darkAt(110);   // .5
/// ```
final class BossSky {
  static const int darkens = 20, lightens = 80;

  /// The flags of a bar.
  static const String darkFlag = 'darken_sky', fogFlag = 'create_fog';

  double _from = 0, _since = 0;
  bool _dark = false;

  /// How dark it is after [ticks] when it was [from] before.
  static double moved(double from, double ticks, {required bool dark}) =>
      (dark ? from + ticks / darkens : from - ticks / lightens).clamp(0, 1);

  double darkAt(double tick) =>
      tick <= _since ? _from : moved(_from, tick - _since, dark: _dark);

  /// Whether it still gets darker or lighter after [tick].
  bool movesAt(double tick) => darkAt(tick) != (_dark ? 1 : 0);

  /// Whether a bar darkens the sky from [tick] on. Without [moves] a change is
  /// already through.
  void follow(bool dark, double tick, {bool moves = true}) {
    if (dark == _dark) return;
    _from = moves ? darkAt(tick) : (dark ? 1 : 0);
    _since = tick;
    _dark = dark;
  }

  void clear() {
    _from = _since = 0;
    _dark = false;
  }
}
