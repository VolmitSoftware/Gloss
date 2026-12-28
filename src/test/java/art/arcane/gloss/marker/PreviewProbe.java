package art.arcane.gloss.marker;

import art.arcane.gloss.api.MarkerAnchor;
import art.arcane.gloss.condition.ShowCondition;
import art.arcane.gloss.editor.PreviewScope;
import art.arcane.gloss.editor.PreviewVectors;
import org.bukkit.util.Vector;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(edge(), choice(), scale());
  }

  private static PreviewVectors edge() {
    PreviewVectors topic = PreviewVectors.topic("marker-edge");
    Vector[] markers = {new Vector(0, 2, 20), new Vector(12, -3, 4), new Vector(0, 0, 0), new Vector(0, 0, -8),
        new Vector(-9, 40, 9)};
    for (Vector marker : markers) {
      for (double yaw : new double[] {0, 30, 51, 135, 180, -90}) {
        for (double pitch : new double[] {0, -40, 60}) {
          for (double margin : new double[] {0.8, 1.4}) {
            EdgeIndicatorMath.Indicator arrow = EdgeIndicatorMath.resolve(yaw, pitch, marker, margin);
            topic.add("yaw", yaw, "pitch", pitch, "margin", margin, "toMarker", marker, "inside", arrow.inside(),
                "x", arrow.screenX(), "y", arrow.screenY(), "bearing", arrow.bearing(),
                "offset", EdgeIndicatorMath.offset(yaw, pitch, arrow));
          }
        }
      }
    }
    return topic;
  }

  private static PreviewVectors choice() {
    PreviewVectors topic = PreviewVectors.topic("marker-choice");
    record Place(String id, double distance, double hideWithin, double maxDistance) {
    }
    List<Place> places = List.of(new Place("far", 200, 0, 256), new Place("near", 10, 0, 256),
        new Place("twin-b", 60, 0, 256), new Place("twin-a", 60, 0, 256), new Place("hidden", 4, 8, 256),
        new Place("edge", 8, 8, 8), new Place("limited", 33, 0, 32));
    for (int cap : new int[] {0, 1, 3, 12}) {
      List<MarkerCandidate> candidates = new ArrayList<>();
      for (Place place : places) {
        MarkerSpec spec = new MarkerSpec(place.id(), MarkerAnchor.position("world", 0, 0, 0), "", null, 0xFFFFFF, null,
            place.hideWithin(), place.maxDistance(), null, null, null, ShowCondition.ALWAYS, 0, false, null, null);
        candidates.add(new MarkerCandidate(MarkerRuntime.of(spec), "world", 0, 0, 0, place.distance()));
      }
      topic.add("markers", places, "maxPerViewer", cap, "shown",
          MarkerSelection.select(candidates, cap).stream().map(MarkerCandidate::id).toList());
    }
    return topic;
  }

  private static PreviewVectors scale() {
    PreviewVectors topic = PreviewVectors.topic("marker-scale");
    for (String expression : new String[] {null, "clamp(marker.distance / 16, 1, 6)", "marker.distance * 9", "0 - 1", "1 / 0",
        "viewer.gone"}) {
      MarkerSpec spec = new MarkerSpec("scaled", MarkerAnchor.position("world", 0, 0, 0), "", null, 0xFFFFFF, expression,
          0, 256, null, null, null, ShowCondition.ALWAYS, 0, false, null, null);
      MarkerRuntime runtime = MarkerRuntime.of(spec);
      for (double distance : new double[] {1, 16, 40, 128, 256}) {
        topic.add("distanceScale", expression, "distance", distance, "scale",
            runtime.scale(PreviewScope.of(Map.of("marker.distance", distance))));
      }
    }
    return topic;
  }
}
