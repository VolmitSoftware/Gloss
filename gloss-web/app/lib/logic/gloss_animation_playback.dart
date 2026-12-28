/// Mirror of Gloss `AnimationClip.java` — which frame an animation shows at a
/// given wall-clock millisecond.
///
/// `AnimationService` builds one clip per document with
/// `targetFramerate = 1000.0 / frameIntervalMs` (`AnimationService.java:81`)
/// and resolves `|animation.<id>|` to `clip.frameAt(M.ms())`. The index math
/// is:
///
/// ```java
/// long tick = (long) (nowMs / (1000.0 / targetFramerate));
/// ASCEND         -> floorMod(tick, count)
/// DESCEND        -> count - 1 - floorMod(tick, count)
/// ASCEND_DESCEND -> ping-pong over 2 * count
/// RANDOM         -> murmur-style 64-bit scramble of tick + (hash(id) << 32)
/// ```
///
/// Everything takes `nowMs` explicitly: the caller owns the clock, tests
/// inject one, and the same millisecond always names the same frame.
library;

import '../model/gloss_animation.dart';
import 'java_long.dart';

/// The frame index behind [glossAnimationFrameAt]; what the strip of frames and
/// the tests address frames by. Always `0` for a single-frame clip.
int glossAnimationFrameIndexAt(GlossAnimationDoc doc, String id, int nowMs) {
  final int count = doc.frames.length;
  if (count <= 1) return 0;
  // `(long) (nowMs / (1000.0 / targetFramerate))` with
  // `targetFramerate = 1000.0 / effectiveInterval` — the double division
  // round-trips, so this is nowMs / effectiveInterval truncated toward zero.
  final int tick = (nowMs / (1000.0 / (1000.0 / doc.effectiveFrameIntervalMs)))
      .truncate();
  return switch (doc.normalizedMode ?? 'ascend') {
    'descend' => count - 1 - _floorMod(tick, count),
    'ascend_descend' => _pingPong(tick, count),
    'random' => _scrambled(tick, id, count),
    _ => _floorMod(tick, count),
  };
}

/// The frames of one round, in the order they show. Empty when chance decides.
List<int> glossAnimationRound(GlossAnimationDoc doc) {
  final int count = doc.frames.length;
  final List<int> up = <int>[for (int index = 0; index < count; index++) index];
  return switch (doc.normalizedMode ?? 'ascend') {
    'descend' => up.reversed.toList(),
    'ascend_descend' => <int>[...up, ...up.reversed],
    'random' => const <int>[],
    _ => up,
  };
}

/// Whether a tick of the server ever falls into [step] of a round. A step that
/// is shorter than a tick can lie between two of them in every round.
bool glossAnimationIsSent(GlossAnimationDoc doc, int step) {
  final int interval = doc.effectiveFrameIntervalMs;
  if (interval >= _tickMs) return true;
  final int round = glossAnimationRound(doc).length * interval;
  // Seen from the start of a round, the ticks lie on the multiples of this.
  final int apart = round.gcd(_tickMs);
  final int start = step * interval;
  return (start + apart - 1) ~/ apart * apart < start + interval;
}

const int _tickMs = 50;

/// The moment nearest to [nowMs] in which [doc] shows the frame [index], so
/// that a clock can stand on it. Null when no moment does, as for a frame that
/// the clip does not have.
int? glossAnimationTimeOf(
  GlossAnimationDoc doc,
  String id,
  int index,
  int nowMs,
) {
  final int count = doc.frames.length;
  if (index < 0 || index >= count) return null;
  if (glossAnimationFrameIndexAt(doc, id, nowMs) == index) return nowMs;
  final int interval = doc.effectiveFrameIntervalMs;
  // The middle of a frame, so that rounding cannot lead to the next one.
  final int from = (nowMs ~/ interval) * interval + interval ~/ 2;
  // Every mode but random shows all frames within two rounds.
  final int rounds = doc.normalizedMode == 'random' ? 64 : 2;
  for (int step = 1; step <= count * rounds; step++) {
    for (final int time in <int>[
      from + step * interval,
      from - step * interval,
    ]) {
      if (time >= 0 && glossAnimationFrameIndexAt(doc, id, time) == index) {
        return time;
      }
    }
  }
  return null;
}

/// `Math.floorMod` for the small values every non-random mode uses.
int _floorMod(int value, int modulus) {
  final int rem = value % modulus;
  return rem < 0 ? rem + modulus : rem;
}

/// `AnimationClip.pingPong`.
int _pingPong(int tick, int count) {
  final int cycle = _floorMod(tick, count * 2);
  return cycle < count ? cycle : (count * 2) - 1 - cycle;
}

const JavaLong _mixA = JavaLong(0xFF51AFD7, 0xED558CCD);
const JavaLong _mixB = JavaLong(0xC4CEB9FE, 0x1A85EC53);

/// `AnimationClip.scrambled`.
int _scrambled(int tick, String id, int count) {
  final JavaLong seed = JavaLong.of(tick);
  JavaLong mixed = JavaLong(
    (seed.hi + javaStringHash(id)) % 0x100000000,
    seed.lo,
  );
  mixed = (mixed ^ mixed >>> 33) * _mixA;
  mixed = (mixed ^ mixed >>> 33) * _mixB;
  return (mixed ^ mixed >>> 33).floorMod(count);
}
