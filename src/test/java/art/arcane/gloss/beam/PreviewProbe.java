package art.arcane.gloss.beam;

import art.arcane.gloss.editor.PreviewVectors;
import org.bukkit.util.Vector;

import java.util.List;

public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    PreviewVectors trail = PreviewVectors.topic("marker-trail");
    Vector eye = new Vector(0, 1.62, 0);
    for (Vector to : new Vector[] {new Vector(3, 1, 4), new Vector(0, 1.62, 0), new Vector(-20, 9, 0)}) {
      for (double spacing : new double[] {0.01, 2, 7}) {
        for (int cap : new int[] {0, 5, 48}) {
          trail.add("from", eye, "to", to, "spacing", spacing, "maxPoints", cap, "points",
              BeamMath.trailPoints(eye, to, spacing, cap));
        }
      }
    }
    PreviewVectors walked = PreviewVectors.topic("marker-trail-walk");
    for (double moved : new double[] {0, 1.9, 2, 2.1}) {
      walked.add("from", eye, "to", new Vector(moved, 1.62, 0), "again",
          BeamMath.shouldResample(eye, new Vector(moved, 1.62, 0)));
    }
    walked.add("from", null, "to", eye, "again", BeamMath.shouldResample(null, eye));
    PreviewVectors beam = PreviewVectors.topic("marker-beam");
    for (Vector to : new Vector[] {new Vector(0, 48, 0), new Vector(6, 2, -3), new Vector(0, 0, 0)}) {
      BeamMath.Transform transform = BeamMath.beamBetween(new Vector(), to, 0.25);
      beam.add("from", new Vector(), "to", to, "width", 0.25, "middle", transform.midpoint(),
          "scale", new double[] {transform.scale().x, transform.scale().y, transform.scale().z},
          "ahead", BeamMath.rotate(transform.rotation(), new Vector(0, 0, 1)),
          "side", BeamMath.rotate(transform.rotation(), new Vector(1, 0, 0)));
    }
    return List.of(trail, walked, beam);
  }
}
