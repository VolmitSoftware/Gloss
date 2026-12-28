package art.arcane.gloss.menu;

import art.arcane.gloss.config.MenuDefinitionData;
import art.arcane.gloss.doc.DocumentParsers;
import art.arcane.gloss.editor.PreviewLooks;
import art.arcane.gloss.editor.PreviewVectors;
import art.arcane.gloss.panel.PanelVisibility;
import art.arcane.gloss.util.common.math.CollisionPlane;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import org.bukkit.Location;
import org.bukkit.util.Vector;

import java.util.ArrayList;
import java.util.List;
import java.util.OptionalDouble;

/** Where the plugin puts a menu and what a look on it hits, for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(transform(), range(), hits(), nearest(), tabs(), looks());
  }

  private static PreviewVectors transform() {
    PreviewVectors vectors = PreviewVectors.topic("menu-transform");
    Vector offset = new Vector(0.5D, 1.2D, 3D);
    Vector component = new Vector(-1D, 0.4D, -0.1D);
    float[][] poses = {{0, 0, 0, 1}, {90, 0, 0, 1}, {-135.5F, 0, 0, 0.5F}, {30, 20, 0, 1}, {30, -20, 15, 2},
      {405, 190, -200, 1.5F}, {180, 0, 90, 1}};
    for (float[] pose : poses) {
      MenuTransform transform = new MenuTransform(new Location(null, 10.5D, 64D, -3.25D), offset, pose[0], pose[1], pose[2], pose[3]);
      Location place = transform.componentPosition(component);
      CollisionPlane plane = transform.createPlane(place.toVector(), 1.5F, 0.5F);
      vectors.add("anchor", new Vector(10.5D, 64D, -3.25D), "offset", offset, "component", component, "yaw", pose[0],
        "pitch", pose[1], "roll", pose[2], "scale", pose[3], "origin", transform.menuOrigin().toVector(),
        "place", place.toVector(), "displayYaw", place.getYaw(), "displayPitch", place.getPitch(),
        "displayRoll", transform.displayRoll(), "right", plane.getRight(), "up", plane.getUp(), "normal", plane.getNormal());
    }
    return vectors;
  }

  private static PreviewVectors range() {
    PreviewVectors vectors = PreviewVectors.topic("menu-range");
    Vector centre = new Vector(1D, 2D, 3D);
    for (String menu : List.of("{\"schemaVersion\":1,\"offset\":[0,0,0],\"maxDistance\":5,\"components\":[]}",
      "{\"schemaVersion\":1,\"offset\":[1,2,2],\"maxDistance\":5,\"components\":[]}", "{\"schemaVersion\":1,\"offset\":[0,0,3],\"components\":[]}")) {
      MenuRange range = MenuRange.of(DocumentParsers.parseJson("range", menu, MenuDefinitionData.class));
      for (double distance : new double[]{0, 4.99, 5, 5.5, 6, 6.5, 40, 1000}) {
        vectors.add("document", JsonParser.parseString(menu), "distance", distance, "holds",
          range.holds(centre, centre.clone().add(new Vector(0D, 0D, distance))));
      }
    }
    return vectors;
  }

  private static PreviewVectors hits() {
    PreviewVectors vectors = PreviewVectors.topic("plane-hit");
    float[][] turns = {{0, 0, 0}, {20, 35, 0}, {0, 180, 0}, {-30, 10, 45}};
    double[][] looks = {{0, 0, 1}, {0.2, 0.05, 1}, {0.24, 0, 1}, {0.26, 0, 1}, {0, 0.13, 1}, {0, 0, -1}, {1, 0, 0}, {-0.1, -0.1, 0.9}};
    for (float[] turn : turns) {
      for (double[] look : looks) {
        CollisionPlane plane = new CollisionPlane(new Vector(0D, 1D, 4D), 2F, 1F);
        plane.rotate(turn[0], turn[1], turn[2]);
        Vector direction = new Vector(look[0], look[1], look[2]).normalize();
        OptionalDouble hit = plane.intersectionDistance(new Vector(0D, 1D, 0D), direction);
        vectors.add("center", new Vector(0D, 1D, 4D), "width", 2, "height", 1, "pitch", turn[0], "yaw", turn[1], "roll", turn[2],
          "eye", new Vector(0D, 1D, 0D), "look", direction, "distance", hit.isPresent() ? hit.getAsDouble() : null);
      }
    }
    return vectors;
  }

  private static PreviewVectors nearest() {
    PreviewVectors vectors = PreviewVectors.topic("nearest-hit");
    for (Double[] distances : new Double[][]{{}, {null}, {3D, 2D, 2D}, {null, 9D}, {4D, 8D}, {8.01D, null}}) {
      List<Integer> targets = new ArrayList<>();
      for (int index = 0; index < distances.length; index++) {
        targets.add(index);
      }
      NearestHit<Integer> hit = NearestHit.of(targets, index -> distances[index] == null ? OptionalDouble.empty()
        : OptionalDouble.of(distances[index]), PanelVisibility.DEFAULT_INTERACTION_RANGE);
      vectors.add("distances", distances, "limit", PanelVisibility.DEFAULT_INTERACTION_RANGE, "hit", hit == null ? null : hit.target());
    }
    return vectors;
  }

  private static PreviewVectors tabs() {
    PreviewVectors vectors = PreviewVectors.topic("menu-tabs");
    for (String component : List.of(
      "{\"id\":\"tabs\",\"offset\":[1,2,3],\"data\":{\"type\":\"tabs\",\"var\":\"page\",\"tabs\":[{\"id\":\"a\",\"label\":\"A\"},{\"id\":\"b\",\"label\":\"B\"},{\"id\":\"c\",\"label\":\"C\"}]}}",
      "{\"id\":\"tabs\",\"offset\":[0,0,0],\"data\":{\"type\":\"tabs\",\"var\":\"page\",\"spacing\":0.8,\"tabs\":[{\"id\":\"a\",\"label\":\"A\"},{\"id\":\"b\",\"label\":\"B\"}]}}")) {
      JsonObject menu = JsonParser.parseString("{\"schemaVersion\":1,\"offset\":[0,0,3],\"components\":[" + component + "]}").getAsJsonObject();
      MenuDefinitionData parsed = DocumentParsers.parseJson("tabs", menu.toString(), MenuDefinitionData.class);
      List<Object> placed = new ArrayList<>();
      MenuComponentExpansion.expand(parsed.getComponents(), null)
        .forEach(expanded -> placed.add(new Placed(expanded.data().id(), expanded.data().offset())));
      vectors.add("document", menu, "placed", placed);
    }
    return vectors;
  }

  private record Placed(String id, Vector offset) {
  }

  private static PreviewVectors looks() {
    PreviewVectors vectors = PreviewVectors.topic("menu-looks");
    JsonObject document = PreviewLooks.document("{\"schemaVersion\":1,\"offset\":[0,0,3],\"components\":[],<looks>}",
      "\"components\":[]");
    MenuDefinitionData menu = DocumentParsers.parseJson("looks", document.toString(), MenuDefinitionData.class);
    PreviewLooks.add(vectors, "", document, scope -> {
      MenuDefinitionData.Variant shown = MenuSession.selectVariant(menu.getVariants(), scope);
      return shown == null ? "" : shown.id();
    });
    return vectors;
  }
}
