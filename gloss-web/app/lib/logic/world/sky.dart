const int _day = 24000;

/// `SkyFade.timeAt`: the time of day while the sky fades, the short way round.
int skyTimeAt(int from, int to, int fadeTicks, int elapsed) {
  if (fadeTicks <= 0 || elapsed >= fadeTicks) return to % _day;
  final int start = from % _day;
  int way = (to - start) % _day;
  if (way > _day ~/ 2) way -= _day;
  final double progress = (elapsed < 0 ? 0 : elapsed) / fadeTicks;
  return (start + (way * progress + .5).floor()) % _day;
}

final class SkyClaim {
  const SkyClaim(this.purpose, {this.time, this.weather, this.fadeTicks = 0});

  final String purpose;
  final int? time;
  final String? weather;
  final int fadeTicks;
}

/// `SkyOwnershipStack`: who claims the sky of one player. The newest claim of
/// the time and of the weather shows, and the one before it comes back.
final class SkyClaims {
  final Map<String, SkyClaim> _claims = <String, SkyClaim>{};

  void push(SkyClaim claim) {
    _claims
      ..remove(claim.purpose)
      ..[claim.purpose] = claim;
  }

  void release(String purpose) => _claims.remove(purpose);

  /// What the player sees, null for the real sky.
  SkyClaim? get shown {
    if (_claims.isEmpty) return null;
    int? time;
    int fade = 0;
    String? weather;
    for (final SkyClaim claim in _claims.values) {
      if (claim.time != null) {
        time = claim.time;
        fade = claim.fadeTicks;
      }
      weather = claim.weather ?? weather;
    }
    return SkyClaim(
      _claims.keys.last,
      time: time,
      weather: weather,
      fadeTicks: fade,
    );
  }
}
