package art.arcane.gloss.motd;

import art.arcane.gloss.editor.PreviewVectors;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.atomic.AtomicLong;
import java.util.random.RandomGenerator;

/** Which entry and icon of the server list the plugin answers with, for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(choice(), icons(), requests(), snapshots(), counts());
  }

  private static PreviewVectors choice() {
    PreviewVectors vectors = PreviewVectors.topic("motd-choice");
    MotdPolicy.Selector lobby = selector(List.of("lobby.example.net"), null, null);
    MotdPolicy.Selector modern = selector(List.of(), 770, null);
    List<MotdPolicy.Candidate> entries = List.of(new MotdPolicy.Candidate(0, 1, MotdPolicy.Selector.ANY),
      new MotdPolicy.Candidate(1, 5, lobby), new MotdPolicy.Candidate(2, 3, modern),
      new MotdPolicy.Candidate(4, 2, MotdPolicy.Selector.ANY));
    for (String mode : List.of("weighted", "sequence", "time", "first")) {
      MotdPolicy.Rotation rotation = new MotdPolicy.Rotation(mode, 60L);
      for (MotdPolicy.Request request : List.of(new MotdPolicy.Request("lobby.example.net", 800),
        new MotdPolicy.Request("other.example.net", null))) {
        for (long time : new long[]{0, 59_999, 60_000, 180_000, 1_790_000_000_000L}) {
          for (double draw : mode.equals("weighted") ? new double[]{0, 0.3, 0.6, 0.99} : new double[]{0}) {
            long position = rotation.position(new AtomicLong(time / 1000), time);
            vectors.add("mode", mode, "intervalSeconds", 60, "hostname", request.hostname(), "protocol",
              request.protocol(), "time", time, "sequence", time / 1000, "draw", draw, "entries", entries,
              "position", position, "chosen", rotation.choose(entries, request, position, drawing(draw)));
          }
        }
      }
    }
    vectors.add("mode", "first", "intervalSeconds", 60, "hostname", "x", "protocol", null, "time", 0, "sequence", 0,
      "draw", 0, "entries", List.of(new MotdPolicy.Candidate(3, 1, lobby)), "position", 0, "chosen",
      new MotdPolicy.Rotation("first", 60L).choose(List.of(new MotdPolicy.Candidate(3, 1, lobby)),
        new MotdPolicy.Request("x", null), 0, drawing(0)));
    return vectors;
  }

  /** Every draw lands at the same share of its range. */
  private static RandomGenerator drawing(double share) {
    return new RandomGenerator() {
      @Override
      public long nextLong() {
        throw new UnsupportedOperationException();
      }

      @Override
      public long nextLong(long bound) {
        return (long) (share * bound);
      }

      @Override
      public int nextInt(int bound) {
        return (int) (share * bound);
      }
    };
  }

  private static MotdPolicy.Selector selector(List<String> hosts, Integer minimum, Integer maximum) {
    return new MotdPolicy.Selector(hosts, minimum, maximum, null, null, null, null, null, null, null);
  }

  private static PreviewVectors icons() {
    PreviewVectors vectors = PreviewVectors.topic("motd-icon");
    for (String mode : List.of("weighted", "sequence", "time", "first")) {
      for (int count : new int[]{0, 1, 3}) {
        for (long position : new long[]{0, 1, 5}) {
          vectors.add("mode", mode, "count", count, "position", position, "draw", 0.7, "icon",
            new MotdPolicy.Rotation(mode, 60L).icon(count, position, drawing(0.7)));
        }
      }
    }
    return vectors;
  }

  private static PreviewVectors requests() {
    PreviewVectors vectors = PreviewVectors.topic("motd-request");
    List<MotdPolicy.Selector> selectors = List.of(MotdPolicy.Selector.ANY, selector(List.of(" Play.Example.net "), null, null),
      selector(List.of("*.example.net", "other.org"), null, null), selector(null, 760, null), selector(null, null, 765),
      selector(List.of("play.example.net"), 760, 765));
    String[] hosts = {"play.example.net", "PLAY.example.net.", "example.net", "a.b.example.net", "badexample.net",
      "other.org\0FML", ""};
    for (MotdPolicy.Selector selector : selectors) {
      for (String host : hosts) {
        for (Integer protocol : new Integer[]{null, 759, 765, 766}) {
          vectors.add("selector", selector, "hostname", host, "protocol", protocol,
            "matches", selector.matchesRequest(new MotdPolicy.Request(host, protocol)));
        }
      }
    }
    return vectors;
  }

  private static PreviewVectors snapshots() {
    PreviewVectors vectors = PreviewVectors.topic("motd-moment");
    List<MotdPolicy.Selector> selectors = List.of(moment(null, null, null, null, null, null, null),
      moment("Europe/Berlin", "20:00", "06:00", null, null, null, null), moment(null, "09:00", "17:30", null, null, null, null),
      moment(null, "09:00", "09:00", null, null, null, null), moment("America/New_York", null, null, List.of(6, 7), null, null, null),
      moment(null, null, null, null, List.of("open", "event"), null, null), moment(null, null, null, null, null, 5, 20));
    for (MotdPolicy.Selector selector : selectors) {
      for (String moment : List.of("2026-12-27T03:30:00Z", "2026-12-28T08:59:59Z", "2026-12-28T09:00:00Z",
        "2026-07-04T17:30:00Z", "2026-07-04T18:00:00Z", "2026-07-06T03:59:00Z")) {
        for (int online : new int[]{4, 5, 21}) {
          String state = online == 5 ? "open" : "closed";
          long time = Instant.parse(moment).toEpochMilli();
          vectors.add("selector", selector, "time", time, "state", state, "online", online,
            "matches", selector.matchesSnapshot(time, state, online));
        }
      }
    }
    return vectors;
  }

  private static MotdPolicy.Selector moment(String zone, String start, String end, List<Integer> days,
                                            List<String> states, Integer minimum, Integer maximum) {
    return new MotdPolicy.Selector(null, null, null, zone, start, end, days, states, minimum, maximum);
  }

  private static PreviewVectors counts() {
    PreviewVectors vectors = PreviewVectors.topic("motd-count");
    for (String mode : List.of("inherit", "fixed", "offset")) {
      for (int[] numbers : new int[][]{{5, 12}, {-20, 12}, {-20, -1}, {Integer.MAX_VALUE, 12}}) {
        vectors.add("mode", mode, "value", numbers[0], "original", numbers[1],
          "count", MotdPolicy.count(mode, numbers[0], numbers[1]));
      }
    }
    return vectors;
  }
}
