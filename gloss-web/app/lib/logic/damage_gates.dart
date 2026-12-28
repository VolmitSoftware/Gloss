import 'dart:math' as math;

import '../model/gloss_damage_indicators.dart';
import 'world/config_defaults.dart';

const int _windowMs = 1000;
const int _msPerTick = 50;

/// How often the plugin takes away the numbers that are over.
const int _sweepTicks = 2;

/// A number that appears over an entity.
typedef DamageShown = ({String entity, bool damage, double amount, int tick});

final class _Pending {
  _Pending(this.damage, this.due, this.change);

  final bool damage;
  final int due;
  double change;
}

/// Which hits become a number: the gates of `DamageIndicatorsService`.
///
/// Everything that happens to an entity while its sample is open joins the
/// first event; the sample shows the change of health, not the sum of hits.
final class DamageGates {
  DamageGates(this.limits, {int most = ConfigDefaults.damageNumbers})
    : _most = math.min(
        most,
        math.max(1, (limits.maxPerSecond * limits.lifetimeMs / 1000).ceil()),
      );

  final GlossDamageIndicatorLimits limits;

  /// How many numbers the whole server shows at once.
  final int _most;
  final List<int> _overAt = <int>[];
  final Map<String, _Pending> _pending = <String, _Pending>{};
  final Map<String, int> _debounced = <String, int>{};
  final List<int> _shownAt = <int>[];

  /// A change of health at [tick], negative for damage.
  void hit(String entity, double change, int tick) {
    final _Pending? open = _pending[entity];
    if (open != null) {
      open.change += change;
      return;
    }
    final int now = tick * _msPerTick;
    if (_pending.length >= limits.maxPendingSamples || _isFull(now)) return;
    final int? until = _debounced[entity];
    if (until != null && until > now) return;
    _debounced[entity] = now + limits.debounceMs;
    _pending[entity] = _Pending(
      change < 0,
      tick + limits.aggregationTicks,
      change,
    );
  }

  /// The numbers that appear at [tick]. Call it before the hits of the tick.
  List<DamageShown> advance(int tick) {
    final int now = tick * _msPerTick;
    if (tick % _sweepTicks == 0) _overAt.removeWhere((int at) => at <= now);
    final List<DamageShown> shown = <DamageShown>[];
    for (final MapEntry<String, _Pending> entry in _pending.entries.toList()) {
      final _Pending sample = entry.value;
      if (sample.due > tick) continue;
      _pending.remove(entry.key);
      final double amount = sample.damage ? -sample.change : sample.change;
      if (amount <= limits.minimumDelta || _isFull(now)) continue;
      _shownAt.add(now);
      if (_overAt.length >= _most) continue;
      _overAt.add(now + limits.lifetimeMs);
      shown.add((
        entity: entry.key,
        damage: sample.damage,
        amount: amount,
        tick: tick,
      ));
    }
    return shown;
  }

  bool _isFull(int now) {
    _shownAt.removeWhere((int at) => now - at >= _windowMs);
    return _shownAt.length >= limits.maxPerSecond;
  }
}
