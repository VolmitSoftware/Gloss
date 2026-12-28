/// What the server works out only every [every] ticks, as the client shows it:
/// it moves in as many [glide] ticks from the last value to the new one.
///
/// ```dart
/// final Vector3 place = stepped(age, placeAt, Vector3.lerp);
/// ```
T stepped<T>(
  double tick,
  T Function(double told) at,
  T Function(T from, T to, double part) mix, {
  int every = temporaryTicks,
  int? glide,
}) {
  final double told = (tick / every).floorToDouble() * every;
  final int ticks = glide ?? every;
  final T to = at(told);
  if (ticks <= 0 || told < every) return to;
  final double part = (tick - told) / ticks;
  return part >= 1 ? to : mix(at(told - every), to, part);
}

/// The last moment the server looked at, for what changes at once.
double toldAt(double tick, {int every = temporaryTicks}) =>
    (tick / every).floorToDouble() * every;

/// How often it looks at what goes away by itself: numbers, bubbles, labels
/// (`TemporaryHologramDisplay`).
const int temporaryTicks = 2;
