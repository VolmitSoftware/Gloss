package art.arcane.gloss.leaderboard;

import art.arcane.gloss.editor.PreviewVectors;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/** The plugin's leaderboard order and period limits for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(ranks(), periods());
  }

  private static PreviewVectors ranks() {
    PreviewVectors vectors = PreviewVectors.topic("leaderboard-rank");
    List<LeaderboardSnapshot.Entry> entries = List.of(entry(1, "Steve", 40, 5), entry(2, "Alex", 40, 7),
      entry(3, "alex", 40, 7), entry(4, "Zed", -3, 9), entry(5, "Bea", Double.NaN, 1), entry(6, "Cid", 90, 0));
    LeaderboardSnapshot snapshot = new LeaderboardSnapshot("kills", 0L, entries);
    for (LeaderboardDoc.Order order : LeaderboardDoc.Order.values()) {
      for (LeaderboardDoc.Reset reset : List.of(LeaderboardDoc.Reset.NEVER, LeaderboardDoc.Reset.DAILY)) {
        for (int size : new int[]{0, 3, 20}) {
          List<String> names = new ArrayList<>();
          for (LeaderboardSnapshot.Entry entry : LeaderboardRanking.rank(snapshot, size, order, reset)) {
            names.add(entry.name());
          }
          vectors.add("entries", entries.stream().map(entry -> new Read(entry.name(), entry.allTime(), entry.period()))
            .toList(), "order", order, "reset", reset, "size", size, "names", names);
        }
      }
    }
    return vectors;
  }

  private static LeaderboardSnapshot.Entry entry(long id, String name, double allTime, double period) {
    return new LeaderboardSnapshot.Entry(new UUID(0L, id), name, allTime, period, 0L);
  }

  private record Read(String name, double allTime, double period) {
  }

  private static PreviewVectors periods() {
    PreviewVectors vectors = PreviewVectors.topic("leaderboard-period");
    for (String moment : List.of("1970-01-01T00:00:00Z", "2026-12-27T17:02:16.500Z", "2026-12-28T00:00:00Z",
      "2027-01-31T23:59:59.999Z", "2028-02-29T12:00:00Z", "2026-03-29T01:30:00Z")) {
      long nowMs = Instant.parse(moment).toEpochMilli();
      for (LeaderboardDoc.Reset reset : LeaderboardDoc.Reset.values()) {
        vectors.add("nowMs", nowMs, "reset", reset, "start", LeaderboardRanking.periodStart(reset, nowMs),
          "next", LeaderboardRanking.nextReset(reset, nowMs));
      }
    }
    return vectors;
  }
}
