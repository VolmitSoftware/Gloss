package art.arcane.gloss.preview;

import art.arcane.gloss.editor.PreviewVectors;
import org.bukkit.Location;
import org.bukkit.util.Vector;

import java.util.List;

/** Where the plugin hangs the card of a container, for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(poses(), moves());
  }

  private static Location eye(double[] values) {
    return new Location(null, values[0], values[1], values[2], (float) values[3], (float) values[4]);
  }

  private static PreviewVectors poses() {
    PreviewVectors vectors = PreviewVectors.topic("card-pose");
    double[][] eyes = {{0, 65.62, 0, 0, 0}, {0, 65.62, 0, 37, 25}, {2, 66, 1, -120, 90}, {2, 66, 1, 200, -90}, {0.5, 65, 3.1, 10, 5}};
    for (double[] eye : eyes) {
      for (double[] target : new double[][]{{0.5, 65.5, 4.5}, {0.5, 65.5, 1.7}}) {
        PreviewPose pose = PreviewPose.of(eye(eye), new Vector(target[0], target[1], target[2]), 1.5D, 1.2F);
        double pixel = PreviewPose.pixel(pose.scale());
        Location at = pose.at(12D, -7D, 3D, pixel);
        Location deep = pose.at(-4D, 2D, 40D, pixel);
        vectors.add("eye", eye, "target", target, "documentScale", 1.5, "viewerScale", 1.2, "anchor", pose.anchor().toVector(),
          "right", pose.right(), "up", pose.up(), "scale", pose.scale(), "pixel", pixel, "at", at.toVector(), "yaw", at.getYaw(),
          "pitch", at.getPitch(), "deep", deep.toVector());
      }
    }
    return vectors;
  }

  private static PreviewVectors moves() {
    PreviewVectors vectors = PreviewVectors.topic("card-moved");
    double[] placed = {0, 65, 0, 359.9, 10};
    Vector target = new Vector(0D, 65D, 4D);
    for (double[] eye : new double[][]{{0, 65, 0, 359.9, 10}, {0.019, 65, 0, 359.9, 10}, {0.02, 65, 0, 359.9, 10},
      {0.012, 65.012, 0.012, 359.9, 10}, {0, 65, 0, 0.1, 10}, {0, 65, 0, 0.5, 10}, {0, 65, 0, 359.4, 10}, {0, 65, 0, 359.9, 10.4},
      {0, 65, 0, 359.9, 10.5}}) {
      vectors.add("placed", placed, "eye", eye, "moved",
        PreviewPose.of(eye(eye), target, 1D, 1F).movedFrom(PreviewPose.of(eye(placed), target, 1D, 1F)));
    }
    return vectors;
  }
}
