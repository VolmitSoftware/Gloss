package art.arcane.gloss.menu.icon;

import art.arcane.gloss.api.IconBillboard;
import art.arcane.gloss.config.icon.TextIconData;
import art.arcane.gloss.editor.PreviewVectors;
import art.arcane.gloss.menu.MenuTransform;
import art.arcane.gloss.util.common.math.CollisionPlane;
import org.bukkit.Location;
import org.bukkit.util.Vector;

import java.util.List;

/** How the plugin places and turns the icons of a menu, for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(billboards(), offsets(), refresh(),
      PreviewVectors.topic("menu-image").add("limit", TextImageRasterCache.MAX_DIMENSION));
  }

  private static PreviewVectors billboards() {
    PreviewVectors vectors = PreviewVectors.topic("menu-billboard");
    Vector center = new Vector(1D, 2D, 3D);
    double[][] viewers = {{1, 2, 0}, {4, 5, -2}, {1, 9, 3}, {1.0001, 9, 3}, {1, 2, 3}, {-3, 2.5, 8}};
    for (IconBillboard billboard : IconBillboard.values()) {
      for (double[] viewer : viewers) {
        CollisionPlane plane = new CollisionPlane(center.clone(), 2F, 1F);
        plane.rotate(15F, 40F, 10F);
        Vector right = plane.getRight().clone();
        Vector up = plane.getUp().clone();
        MenuIcon.orientBillboardPlane(plane, billboard, new Vector(viewer[0], viewer[1], viewer[2]));
        vectors.add("billboard", billboard.name(), "center", center, "right", right, "up", up,
          "viewer", viewer, "turnedRight", plane.getRight(), "turnedUp", plane.getUp(), "normal", plane.getNormal());
      }
    }
    return vectors;
  }

  private static PreviewVectors offsets() {
    PreviewVectors vectors = PreviewVectors.topic("menu-icon-offset");
    vectors.add("icon", "item", "offset", ItemMenuIcon.itemOffset(1));
    vectors.add("icon", "items", "offset", ItemMenuIcon.itemOffset(5));
    vectors.add("icon", "block", "offset", ItemMenuIcon.blockOffset());
    MenuTransform flat = new MenuTransform(new Location(null, 0D, 0D, 0D), new Vector(), 0F, 0F, 0F, 1F);
    for (float scaleY : new float[]{1F, 2.5F}) {
      vectors.add("icon", "text", "scaleY", scaleY, "offset",
        MenuIcon.textBoundingBoxCenter(flat, new Location(null, 0D, 0D, 0D), scaleY));
    }
    return vectors;
  }

  private static PreviewVectors refresh() {
    PreviewVectors vectors = PreviewVectors.topic("menu-text-refresh");
    for (Integer ticks : new Integer[]{null, 1, 7}) {
      for (String text : List.of("plain", "&acolour", "{{ viewer.name }}", "|animation.arrows|", "{{ time.ms }}",
        "{{ marquee('abc', 2, 4) }}", "{{ wave('abc') }}", "%player_name%", "{{ time.ticks }}")) {
        for (boolean functions : new boolean[]{true, false}) {
          vectors.add("refreshTicks", ticks, "text", text, "functions", functions, "every",
            TextMenuIcon.refreshInterval(new TextIconData(text, null, ticks, null), text, functions));
        }
      }
    }
    return vectors;
  }
}
