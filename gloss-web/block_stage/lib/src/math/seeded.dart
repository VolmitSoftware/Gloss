import 'dart:math' as math;

/// Random numbers that are the same for the same seed in every browser.
final class Seeded {
  Seeded(int seed) : _state = _scramble(seed);

  Seeded.of(int seed, int a, [int b = 0])
    : _state = _scramble(_scramble(_scramble(seed) ^ a) ^ b);

  int _state;
  double? _spare;

  // 32 bit throughout: a product of two larger numbers is not exact in a page.
  static int _multiply(int a, int b) =>
      ((a & 0xFFFF) * b + ((((a >>> 16) * b) & 0xFFFF) << 16)) & 0xFFFFFFFF;

  static int _scramble(int value) {
    int h = (value + 0x9E3779B9) & 0xFFFFFFFF;
    h = _multiply(h ^ (h >>> 16), 0x85EBCA6B);
    h = _multiply(h ^ (h >>> 13), 0xC2B2AE35);
    return (h ^ (h >>> 16)) & 0xFFFFFFFF;
  }

  int nextBits() {
    _state = (_state + 0x6D2B79F5) & 0xFFFFFFFF;
    int t = _multiply(_state ^ (_state >>> 15), _state | 1);
    t = (t ^ (t + _multiply(t ^ (t >>> 7), t | 61))) & 0xFFFFFFFF;
    return (t ^ (t >>> 14)) & 0xFFFFFFFF;
  }

  double nextDouble() => nextBits() / 4294967296;

  int nextInt(int below) => (nextDouble() * below).floor();

  bool nextBool() => nextBits() & 1 == 1;

  double nextGaussian() {
    final double? spare = _spare;
    if (spare != null) {
      _spare = null;
      return spare;
    }
    double a, b, size;
    do {
      a = nextDouble() * 2 - 1;
      b = nextDouble() * 2 - 1;
      size = a * a + b * b;
    } while (size >= 1 || size == 0);
    final double factor = math.sqrt(-2 * math.log(size) / size);
    _spare = b * factor;
    return a * factor;
  }
}
