import 'dart:math' as math;

import 'world_creature.dart';

/// What presses did to one creature: it gets hits until it falls over and
/// another one comes, and it sneaks for a while.
final class CreatureLife {
  double _taken = 0, _last = 0;
  int _hitAt = 0;
  double? _whole;
  int? _sneaksUntil;

  /// The most that one hit takes: a wooden sword without its edge.
  static const double strength = 3;

  /// Ticks from the last hit until another creature stands there.
  static const int backAfter = deathTicks + 20;

  static const int _sneakMs = 2000;

  static double _ticks(int ms) => ms / 50;

  /// Hits the one that came with [whole] health, at [ms] of the clock. False
  /// while it is falling.
  bool hit(double whole, int ms) {
    final CreatureState now = at(whole, ms);
    if (now.health <= 0) return false;
    _last = math.min(strength, now.health);
    _taken = whole - now.health + _last;
    _hitAt = ms;
    return true;
  }

  void sneak(int ms) => _sneaksUntil = ms + _sneakMs;
  bool sneaks(int ms) => _sneaksUntil != null && ms < _sneaksUntil!;

  /// The creature at [ms]. Without a clock that [plays] a hit is over at once.
  CreatureState at(double whole, int ms, {bool plays = true}) {
    if (whole != _whole) {
      _whole = whole;
      _taken = _last = 0;
    }
    final double since = plays
        ? _ticks(math.max(0, ms - _hitAt))
        : double.infinity;
    final bool falls = _taken > 0 && _taken >= whole;
    if (_taken <= 0 || falls && since >= backAfter) {
      return CreatureState._(whole, 0, double.infinity, false);
    }
    return CreatureState._(whole - _taken, _last, since, falls);
  }
}

final class CreatureState {
  const CreatureState._(this.health, this.damage, this.sinceHit, this._falls);

  final double health;

  /// What the last hit took, and how many ticks ago that was.
  final double damage, sinceHit;
  final bool _falls;

  bool get isHurt => sinceHit < hurtTicks;

  /// How long it has been falling over.
  double? get dying => _falls ? sinceHit : null;

  /// Whether it looks different a moment later.
  bool get moves => _falls || isHurt;
}
