package art.arcane.gloss.panel;

import art.arcane.gloss.editor.PreviewVectors;
import art.arcane.gloss.menu.MenuTransform;
import org.bukkit.util.Vector;

import java.util.List;
import java.util.UUID;

/** Where the plugin's panels hang, for the web editor's comparison. */
public final class PreviewProbe {
  private static final UUID WORLD = new UUID(1L, 2L);

  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(placed(), followed(), reach());
  }

  private static PanelTransform transform(double[] values) {
    return new PanelTransform("minecraft:overworld", WORLD, values[0], values[1], values[2], values[3], values[4],
      values[5], values[6]);
  }

  private static PreviewVectors placed() {
    PreviewVectors vectors = PreviewVectors.topic("panel-transform");
    Vector offset = new Vector(0D, 1.5D, 3D);
    for (double[] values : new double[][]{{10, 64, 5, 0, 0, 0, 1}, {10, 64, 5, 90, 0, 0, 2}, {-3.5, 70, 8, -30, 20, 10, 0.5}}) {
      for (double uiScale : new double[]{1, 1.25}) {
        MenuTransform transform = PanelPlacement.menuTransform(transform(values), null, offset, uiScale);
        vectors.add("transform", values, "offset", offset, "uiScale", uiScale, "origin", transform.menuOrigin().toVector(),
          "place", transform.componentPosition(new Vector(1D, 0D, 0D)).toVector(), "scale", transform.scale());
      }
    }
    return vectors;
  }

  private static PreviewVectors followed() {
    PreviewVectors vectors = PreviewVectors.topic("panel-follow");
    double[][] poses = {{10, 64, 5, 0, 0}, {10, 64, 5, 90, 30}, {-2, 70, 1.5, -170, -45}};
    double[][] transforms = {{0, 1, 2, 0, 0, 0, 1}, {1, 2, 3, 5, 10, 15, 0.5}};
    for (double[] values : transforms) {
      for (double[] pose : poses) {
        PanelFollowPose target = new PanelFollowPose("minecraft:overworld", WORLD, pose[0], pose[1], pose[2], (float) pose[3],
          (float) pose[4]);
        for (PanelFollowRotation rotation : PanelFollowRotation.values()) {
          PanelDefinition panel = PanelDefinition.create("own", "menu", transform(values))
            .withFollow(PanelFollow.player(new UUID(0L, 1L), rotation));
          vectors.add("transform", values, "target", pose, "rotation", rotation, "placed",
            values(PanelFollowTransform.resolve(panel, target)));
        }
      }
    }
    PanelDefinition still = PanelDefinition.create("own", "menu", transform(transforms[1]));
    vectors.add("transform", transforms[1], "target", poses[1], "rotation", null, "placed",
      values(PanelFollowTransform.resolve(still, new PanelFollowPose("minecraft:overworld", WORLD, 10, 64, 5, 90, 30))));
    return vectors;
  }

  private static double[] values(PanelTransform transform) {
    return new double[]{transform.x(), transform.y(), transform.z(), transform.yaw(), transform.pitch(), transform.roll(),
      transform.scale()};
  }

  private static PreviewVectors reach() {
    PreviewVectors vectors = PreviewVectors.topic("panel-reach");
    vectors.add("viewRange", PanelVisibility.publicAccess().viewRange(), "interactionRange",
      PanelVisibility.publicAccess().interactionRange());
    for (double distance : new double[]{7.99, 8, 8.01, 64, 64.1}) {
      vectors.add("distance", distance, "seen", PanelReach.within(distance * distance, PanelVisibility.DEFAULT_VIEW_RANGE),
        "pressed", PanelReach.within(distance * distance, PanelVisibility.DEFAULT_INTERACTION_RANGE));
    }
    return vectors;
  }
}
