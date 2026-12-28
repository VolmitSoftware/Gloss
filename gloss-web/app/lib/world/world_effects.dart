import 'dart:math' as math;

import 'package:block_stage/block_stage.dart'
    show ParticleBirth, Seeded, Vector3;
import 'package:block_stage/block_stage.dart' as blocks show ParticleSource;

import '../logic/color_value.dart';
import '../logic/mc_text.dart' show mcNamedColors;
import '../logic/preview_expr.dart';
import '../logic/scoreboard_selection.dart' show GlossConditionContext;
import '../logic/world/sky.dart';
import '../stage/hud/stage_event.dart';
import 'world_items.dart';

/// What actions leave behind in the world for a while: particles, a glowing
/// player, another time of day.
final class WorldEffects {
  final List<_Burst> _bursts = <_Burst>[];
  final Map<String, _Glow> _glows = <String, _Glow>{};
  SkyClaims _claims = SkyClaims();
  int _count = 0;

  void clear() {
    _bursts.clear();
    _glows.clear();
    _claims = SkyClaims();
    _said = null;
  }

  /// Does what [event] asks for. False ends the list of actions
  /// (`TakeMenuAction`). [scope] reads its numbers, and [at] is where the
  /// player stands.
  bool answer(
    WorldEvent event,
    double tick, {
    required GlossConditionContext scope,
    required WorldItems items,
    required Vector3 at,
    required int time,
    required void Function(String message) tell,
  }) {
    final Map<String, Object?> action = event.action;
    switch (event.type) {
      case 'give':
        items.give(stackNamed(_material(action), _amount(action, scope)));
      case 'take':
        final String name = _material(action);
        final int amount = _amount(action, scope);
        if (items.countOf(name) < amount) {
          if (action['denyMessage'] case final String deny) tell(deny);
          return false;
        }
        items.remove(name, amount);
      case 'effect':
        final String effect = _plain('${action['effect']}');
        final int level = (_whole(action['amplifier']) ?? 0) + 1;
        _say(level > 1 ? '$effect $level' : effect, tick);
      case 'particle':
        _bursts.add(
          _Burst(
            'burst-${_count++}',
            _plain('${action['particle']}'),
            tick.floor(),
            (_whole(action['count']) ?? 1).clamp(1, 1024),
            math.max(0, (action['offset'] as num? ?? 0).toDouble()),
            at,
          ),
        );
        if (_bursts.length > _mostBursts) _bursts.removeAt(0);
      case 'glow':
        _glow(action, tick);
      case 'sky':
        _claim(action, tick, time);
      case final String other:
        _say(other, tick);
    }
    return true;
  }

  static const int _mostBursts = 16;

  static String _plain(String key) => key.substring(key.indexOf(':') + 1);

  static String _material(Map<String, Object?> action) =>
      switch (action['item']) {
        {'item': final String item} => item,
        {'block': final String block} => block,
        _ => 'stone',
      };

  /// `ShopAmounts.resolve`.
  static int _amount(Map<String, Object?> action, GlossConditionContext scope) {
    try {
      final Object value = evalPreviewExpr(
        parsePreviewExpr('${action['amount'] ?? 1}'),
        scope,
      );
      return value is num ? value.round().clamp(1, 2304) : 1;
    } on PExprException {
      return 1;
    }
  }

  static int? _whole(Object? value) => value is num ? value.toInt() : null;

  // --- words --------------------------------------------------------------------

  ({String words, double tick})? _said;

  void _say(String words, double tick) => _said = (words: words, tick: tick);

  /// The name of an effect of the last two seconds that cannot be drawn.
  String? saidAt(double tick) => switch (_said) {
    final ({String words, double tick}) said
        when tick >= said.tick && tick < said.tick + 40 =>
      said.words,
    _ => null,
  };

  // --- particles ------------------------------------------------------------------

  Iterable<blocks.ParticleSource> particlesAt(double tick) sync* {
    for (final _Burst burst in _bursts) {
      if (tick < burst.tick + _lives) yield burst.source;
    }
  }

  /// The longest that particles of the game stay.
  static const int _lives = 100;

  // --- glow -----------------------------------------------------------------------

  /// `GlowService`: the highest priority, then the first by its purpose. The
  /// color of whom it is on, null for nobody.
  int? glowOf(String who, double tick) {
    String? wins;
    for (final MapEntry<String, _Glow> it in _glows.entries) {
      if (it.value.who != who || tick >= it.value.until) continue;
      final _Glow? before = _glows[wins];
      if (before == null ||
          it.value.priority > before.priority ||
          it.value.priority == before.priority && it.key.compareTo(wins!) < 0) {
        wins = it.key;
      }
    }
    return _glows[wins]?.color;
  }

  void _glow(Map<String, Object?> action, double tick) {
    final String purpose = switch (action['purpose']) {
      final String purpose when purpose.trim().isNotEmpty => purpose.trim(),
      _ => 'action',
    };
    final String written = '${action['color']}'.trim().toLowerCase();
    final int? color =
        mcNamedColors[written] ??
        switch (huiParseHexColor(written)) {
          HuiColorParts(:final int r, :final int g, :final int b) =>
            r << 16 | g << 8 | b,
          null => null,
        };
    if (color == null) return;
    final int ticks = math.max(0, _whole(action['ticks']) ?? 0);
    _glows[purpose] = _Glow(
      'player',
      color,
      _whole(action['priority']) ?? 0,
      ticks == 0 ? double.infinity : tick + ticks,
    );
  }

  // --- sky ------------------------------------------------------------------------

  /// Where the time of day comes from, and since when.
  ({int from, double tick}) _fade = (from: 0, tick: 0);

  int timeAt(int own, double tick) => switch (_claims.shown) {
    SkyClaim(:final int time, :final int fadeTicks) => skyTimeAt(
      _fade.from,
      time,
      fadeTicks,
      math.max(0, (tick - _fade.tick).floor()),
    ),
    _ => own,
  };

  bool get isRaining => !const <String>{
    '',
    'clear',
  }.contains((_claims.shown?.weather ?? '').toLowerCase());

  void _claim(Map<String, Object?> action, double tick, int own) {
    final String purpose = '${action['purpose']}'.trim();
    final String? time = action['time']?.toString().trim();
    final String? weather = action['weather']?.toString().trim();
    _fade = (from: timeAt(own, tick), tick: tick);
    if (time?.toLowerCase() == 'reset' || weather?.toLowerCase() == 'reset') {
      return _claims.release(purpose);
    }
    _claims.push(
      SkyClaim(
        purpose,
        time: time == null ? null : int.tryParse(time),
        weather: weather,
        fadeTicks: (_whole(action['fadeTicks']) ?? 0).clamp(0, 72000),
      ),
    );
  }

  /// Whether something still changes after [tick].
  bool movesAt(double tick) =>
      saidAt(tick) != null ||
      _bursts.any((_Burst it) => tick < it.tick + _lives) ||
      _glows.values.any(
        (_Glow it) => it.until.isFinite && tick < it.until + 1,
      ) ||
      tick < _fade.tick + (_claims.shown?.fadeTicks ?? 0) + 1;
}

final class _Burst {
  _Burst(this.key, this.type, this.tick, this.count, this.offset, this.at);

  final String key, type;
  final int tick, count;
  final double offset;
  final Vector3 at;

  late final blocks.ParticleSource source = blocks.ParticleSource(
    key,
    type: type,
    seed: tick,
    until: tick + 1.0,
    births: (int now) => now == tick ? _births() : const <ParticleBirth>[],
  );

  /// The server spawns them with a speed of 1 when nobody gives one.
  List<ParticleBirth> _births() => ParticleBirth.burst(
    Seeded(tick),
    at,
    count: count,
    spread: Vector3(offset, offset, offset),
    speed: 1,
  );
}

final class _Glow {
  const _Glow(this.who, this.color, this.priority, this.until);

  final String who;
  final int color, priority;
  final double until;
}
