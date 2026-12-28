/// The order of a leaderboard and its periods, all in UTC:
/// `LeaderboardRanking.java`.
library;

import 'dart:math' as math;

typedef LeaderboardEntry = ({String name, double allTime, double period});

double leaderboardValue(LeaderboardEntry entry, String reset) =>
    reset == 'never' ? entry.allTime : entry.period;

/// The first [size] of [entries]. Equal values stand by name.
List<LeaderboardEntry> rankLeaderboard(
  Iterable<LeaderboardEntry> entries, {
  required int size,
  String order = 'desc',
  String reset = 'never',
}) {
  final int direction = order == 'asc' ? 1 : -1;
  final List<LeaderboardEntry> ranked = <LeaderboardEntry>[...entries]
    ..sort((LeaderboardEntry a, LeaderboardEntry b) {
      final int byValue = leaderboardValue(
        a,
        reset,
      ).compareTo(leaderboardValue(b, reset));
      return byValue == 0 ? a.name.compareTo(b.name) : byValue * direction;
    });
  return ranked.sublist(0, math.min(size, ranked.length));
}

/// When the period at [nowMs] began, or 0 for a board that never resets.
int leaderboardPeriodStart(String reset, int nowMs) {
  final DateTime now = _utc(nowMs);
  return switch (reset) {
    'hourly' => DateTime.utc(now.year, now.month, now.day, now.hour),
    'daily' => DateTime.utc(now.year, now.month, now.day),
    'weekly' => DateTime.utc(now.year, now.month, now.day - now.weekday + 1),
    'monthly' => DateTime.utc(now.year, now.month),
    _ => _utc(0),
  }.millisecondsSinceEpoch;
}

/// When the next period begins, or 0 for a board that never resets.
int leaderboardNextReset(String reset, int nowMs) {
  final DateTime start = _utc(leaderboardPeriodStart(reset, nowMs));
  return switch (reset) {
    'hourly' => start.add(const Duration(hours: 1)),
    'daily' => start.add(const Duration(days: 1)),
    'weekly' => start.add(const Duration(days: 7)),
    'monthly' => DateTime.utc(start.year, start.month + 1),
    _ => _utc(0),
  }.millisecondsSinceEpoch;
}

DateTime _utc(int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
