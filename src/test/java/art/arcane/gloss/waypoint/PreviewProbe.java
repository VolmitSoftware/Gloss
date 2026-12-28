package art.arcane.gloss.waypoint;

import art.arcane.gloss.api.MarkerAnchor;
import art.arcane.gloss.api.WaypointSpec;
import art.arcane.gloss.editor.PreviewVectors;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(choice(), changes(), style());
  }

  private static PreviewVectors choice() {
    PreviewVectors topic = PreviewVectors.topic("waypoint-choice");
    double[][] places = {{40, 64, 0}, {-5, 70, 5}, {0, 64, 300}, {40, 64, 0.0}, {3, 64, -90}};
    for (double range : new double[] {0, 64}) {
      for (int cap : new int[] {0, 2, 5}) {
        List<WaypointTarget> targets = new ArrayList<>();
        for (int index = 0; index < places.length; index++) {
          targets.add(target("w" + (places.length - index), range, places[index], 0, 65.62, 0));
        }
        topic.add("eye", new double[] {0, 65.62, 0}, "places", List.of(places), "range", range, "maxPerViewer", cap,
            "shown", WaypointTracker.capByDistance(targets, 0, 65.62, 0, cap).stream().map(PreviewProbe::shown).toList());
      }
    }
    return topic;
  }

  private static PreviewVectors changes() {
    PreviewVectors topic = PreviewVectors.topic("waypoint-changes");
    double[][] walks = {{0, 0}, {0.4, 0}, {0.9, 0}, {1.2, 0}, {30, 0}, {30.3, 0}, {31, 0}, {36, 4}, {-40, 4}, {2, 2}};
    for (double range : new double[] {0, 32}) {
      WaypointTracker tracker = new WaypointTracker();
      UUID viewer = new UUID(0, 1);
      List<Object> steps = new ArrayList<>();
      for (double[] walk : walks) {
        WaypointTarget seen = target("home", range, new double[] {0, 64, 10}, walk[0], 65.62, walk[1]);
        WaypointTarget moving = target("pet", 0, new double[] {walk[0] * 0.5, 64, 0}, walk[0], 65.62, walk[1]);
        List<WaypointTracker.Change> changes = tracker.reconcile(viewer, walk[0] < 0 ? List.of(moving) : List.of(seen, moving));
        steps.add(List.of(List.of(walk[0], walk[1]),
            changes.stream().map(change -> List.of(change.operation().name(), change.id())).toList()));
      }
      topic.add("range", range, "steps", steps);
    }
    return topic;
  }

  private static PreviewVectors style() {
    PreviewVectors topic = PreviewVectors.topic("waypoint-style");
    for (String style : new String[] {"default", "bowtie", "minecraft:bowtie", "kings:crown"}) {
      WaypointStyleKey key = new WaypointStyleKey(style);
      for (String fallback : new String[] {"bowtie", " BowTie", "default", ""}) {
        for (boolean loaded : new boolean[] {true, false}) {
          topic.add("style", style, "fallback", fallback, "loaded", loaded, "shown", key.select(fallback, loaded));
        }
      }
    }
    return topic;
  }

  private static WaypointTarget target(String id, double range, double[] place, double eyeX, double eyeY, double eyeZ) {
    return WaypointTarget.seen(new WaypointSpec(id, MarkerAnchor.position("world", place[0], place[1], place[2]),
        0x33AAFF, "default", range), place[0], place[1], place[2], eyeX, eyeY, eyeZ, "default");
  }

  private static List<Object> shown(WaypointTarget target) {
    List<Object> values = new ArrayList<>();
    values.add(target.id());
    values.add(target.azimuthRadians());
    return values;
  }
}
