import 'dart:math' as math;

import '../model/gloss_surface.dart';
import 'surface_queue.dart';
import 'world/boss_sky.dart';

/// One surface that is sent once or several times: what shows when, and what
/// became of each sending. The ticks count from the start of the run.
///
/// ```dart
/// final SurfaceRun run = SurfaceRun(ticks: 60, policy: policy)..send(0);
/// run.shownSince(25);   // 0
/// ```
final class SurfaceRun {
  SurfaceRun({
    required this.ticks,
    this.policy = const SurfacePolicy(),
    this.priority = 40,
  });

  /// How long one showing takes.
  final int ticks;
  final SurfacePolicy policy;
  final int priority;

  /// The pause after the last showing, before the next one can begin.
  static const int pause = 20;

  final List<int> _sent = <int>[];
  List<({int from, int to})>? _shown;
  List<({int tick, SurfaceOutcome outcome})> _answers =
      const <({int tick, SurfaceOutcome outcome})>[];

  /// How long one showing of [shown] holds its place in the queue.
  static int showTicks(String surface, GlossSurfacePresentation shown) =>
      surface == glossSurfaceKindTitle
      ? math.max(1, _stay(shown) + _fades(shown))
      : shown.ttlTicks ?? defaultTicks;

  /// The time between two showings of a title that repeats. It never repeats
  /// before its stay is over.
  static int repeatEvery(GlossSurfacePresentation shown) =>
      math.max(_stay(shown), shown.repeatTicks ?? 0);

  static const int defaultTicks = 100;

  static int _stay(GlossSurfacePresentation shown) =>
      shown.stayTicks ?? glossSurfaceDefaultStayTicks;

  static int _fades(GlossSurfacePresentation shown) =>
      (shown.fadeInTicks ?? glossSurfaceDefaultFadeInTicks) +
      (shown.fadeOutTicks ?? glossSurfaceDefaultFadeOutTicks);

  void send(int tick) {
    _sent
      ..add(tick)
      ..sort();
    _shown = null;
  }

  /// What became of each sending.
  List<({int tick, SurfaceOutcome outcome})> get answers {
    _play();
    return _answers;
  }

  /// When the showing at [tick] began, or null while nothing shows.
  double? shownSince(double tick) {
    for (final ({int from, int to}) each in _play()) {
      if (tick >= each.from && tick < each.to) return each.from.toDouble();
    }
    return null;
  }

  /// How dark the sky is at [tick] when every showing darkens it.
  double darkAt(double tick) {
    double dark = 0, at = 0;
    for (final ({int from, int to}) each in _play()) {
      if (each.from >= tick) break;
      dark = BossSky.moved(dark, each.from - at, dark: false);
      at = math.min(tick, each.to.toDouble());
      dark = BossSky.moved(dark, at - each.from, dark: true);
    }
    return BossSky.moved(dark, math.max(0, tick - at), dark: false);
  }

  int get length => _play().fold(
    pause,
    (int most, ({int from, int to}) each) => math.max(most, each.to + pause),
  );

  List<({int from, int to})> _play() {
    if (_shown case final List<({int from, int to})> shown) return shown;
    final SurfaceQueue<int> queue = SurfaceQueue<int>();
    final List<({int from, int to})> shown = <({int from, int to})>[];
    final List<({int tick, SurfaceOutcome outcome})> answers =
        <({int tick, SurfaceOutcome outcome})>[];
    SurfaceActive<int>? active;
    void see(SurfaceActive<int>? now, int tick) {
      if (identical(now, active)) return;
      if (active case final SurfaceActive<int> before) {
        shown.add((from: before.startedAt, to: math.min(before.endsAt, tick)));
      }
      active = now;
    }

    // The server looks at the queue with every tick, but it only changes when
    // something is sent or ends.
    void until(int tick) {
      while (active != null && active!.endsAt <= tick) {
        final int end = active!.endsAt;
        see(queue.advance(end), end);
      }
    }

    for (final int tick in _sent) {
      until(tick);
      final SurfaceOutcome outcome = queue.offer(
        SurfaceRequest<int>(
          purpose: 'surface',
          content: '',
          priority: priority,
          durationTicks: ticks,
          policy: policy,
          value: tick,
        ),
        tick,
      );
      answers.add((tick: tick, outcome: outcome));
      see(queue.advance(tick), tick);
    }
    while (active != null) {
      final int end = active!.endsAt;
      see(queue.advance(end), end);
    }
    _answers = answers;
    return _shown = shown;
  }
}
