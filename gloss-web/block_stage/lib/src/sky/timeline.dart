import '../math/spring.dart';

const double dayTicks = 24000;

/// Values between the marks of a day, as the client's day timeline holds them.
final class DayTrack<T> {
  const DayTrack(this.marks, this.blend);

  final List<(double, T)> marks;
  final T Function(T from, T to, double t) blend;

  T at(double dayTime) {
    final double time = dayTime % dayTicks;
    for (int i = 0; i < marks.length; i++) {
      final (double tick, T value) = marks[i];
      if (time >= tick) continue;
      final (double before, T from) = i == 0 ? marks.last : marks[i - 1];
      final double start = i == 0 ? before - dayTicks : before;
      return blend(from, value, (time - start) / (tick - start));
    }
    final (double tick, T from) = marks.last;
    final (double next, T to) = marks.first;
    return blend(from, to, (time - tick) / (next + dayTicks - tick));
  }
}

int blendColour(int from, int to, double t) {
  int part(int shift) {
    final int a = (from >> shift) & 0xFF, b = (to >> shift) & 0xFF;
    return (a + (b - a) * t).round() << shift;
  }

  return part(24) + part(16) + part(8) + part(0);
}

int multiplyColour(int a, int b) {
  int part(int shift) =>
      (((a >> shift) & 0xFF) * ((b >> shift) & 0xFF) / 255).round() << shift;
  return part(24) + part(16) + part(8) + part(0);
}

const DayTrack<int> skyTint = DayTrack<int>(<(double, int)>[
  (133, 0xFFFFFFFF),
  (11867, 0xFFFFFFFF),
  (13670, 0xFF000000),
  (22330, 0xFF000000),
], blendColour);

const DayTrack<int> fogTint = DayTrack<int>(<(double, int)>[
  (133, 0xFFFFFFFF),
  (11867, 0xFFFFFFFF),
  (13670, 0xFF0F0F16),
  (22330, 0xFF0F0F16),
], blendColour);

const DayTrack<int> cloudTint = DayTrack<int>(<(double, int)>[
  (133, 0xFFFFFFFF),
  (11867, 0xFFFFFFFF),
  (13670, 0xFF191926),
  (22330, 0xFF191926),
], blendColour);

const DayTrack<int> skyLightTint = DayTrack<int>(<(double, int)>[
  (730, 0xFFFFFFFF),
  (11270, 0xFFFFFFFF),
  (13140, 0xFF7A7AFF),
  (22860, 0xFF7A7AFF),
], blendColour);

const DayTrack<double> skyLightStrength = DayTrack<double>(<(double, double)>[
  (730, 1),
  (11270, 1),
  (13140, 0.24),
  (22860, 0.24),
], lerpDouble);

const DayTrack<double> starStrength = DayTrack<double>(<(double, double)>[
  (92, 0.037),
  (627, 0),
  (11373, 0),
  (11732, 0.016),
  (11959, 0.044),
  (12399, 0.143),
  (12729, 0.258),
  (13228, 0.5),
  (22772, 0.5),
  (23032, 0.364),
  (23356, 0.225),
  (23758, 0.101),
], lerpDouble);

const DayTrack<int> duskBand = DayTrack<int>(<(double, int)>[
  (71, 0x5FEFA333),
  (310, 0x29F5BA33),
  (565, 0x06FBD433),
  (730, 0x00FFE533),
  (11270, 0x00FFE533),
  (11397, 0x04FCD833),
  (11522, 0x0FF9CB33),
  (11690, 0x29F5BA33),
  (11929, 0x5FEFA333),
  (12243, 0xB1E78733),
  (12358, 0xCCE47E33),
  (12512, 0xE9E07233),
  (12613, 0xF6DD6B33),
  (12732, 0xFEDA6333),
  (12841, 0xFED75C33),
  (13035, 0xECD25133),
  (13252, 0xC1CC4733),
  (13775, 0x36BE3733),
  (13888, 0x1FBB3533),
  (14039, 0x09B73333),
  (14192, 0x00B33333),
  (21807, 0x00B23333),
  (21961, 0x09B73333),
  (22112, 0x1FBB3533),
  (22225, 0x36BE3733),
  (22748, 0xC1CC4733),
  (22965, 0xECD25133),
  (23159, 0xFED75C33),
  (23272, 0xFEDA6333),
  (23488, 0xE9E07233),
  (23642, 0xCCE47E33),
  (23757, 0xB1E78733),
], blendColour);

/// Degrees the sun has turned since noon.
double sunAngleAt(double dayTime) =>
    360 * _dayCurve(((dayTime - 6000) % dayTicks) / dayTicks);

/// cubic-bezier(0.362, 0.241, 0.638, 0.759), which holds the sun near noon and
/// midnight a little longer.
double _dayCurve(double x) {
  double low = 0, high = 1;
  for (int i = 0; i < 40; i++) {
    final double middle = (low + high) / 2;
    if (_bezier(middle, 0.362, 0.638) < x) {
      low = middle;
    } else {
      high = middle;
    }
  }
  return _bezier((low + high) / 2, 0.241, 0.759);
}

double _bezier(double t, double a, double b) {
  final double s = 1 - t;
  return 3 * s * s * t * a + 3 * s * t * t * b + t * t * t;
}
