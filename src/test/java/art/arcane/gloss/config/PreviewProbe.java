package art.arcane.gloss.config;

import art.arcane.gloss.editor.PreviewScope;
import art.arcane.gloss.editor.PreviewVectors;
import art.arcane.gloss.expr.ExprException;

import java.util.List;
import java.util.Map;

/** The movement of a part of a menu for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    PreviewVectors vectors = PreviewVectors.topic("menu-motion");
    String[][] motions = {{null, null, null, null, null}, {"0.5", "-1", "time.seconds / 2", null, null},
      {"sin(time.seconds)", null, null, "1 + time.seconds", "5"}, {null, null, null, "-3", "time.seconds * 100"},
      {null, null, null, "0", "2.5 * time.seconds"}, {"1 / (time.seconds - 1)", null, null, null, "0"},
      {null, "1", null, null, "-4 * time.seconds"}};
    for (String[] motion : motions) {
      ComponentMotion compiled = ComponentMotion.of(motion[0], motion[1], motion[2], motion[3], motion[4]);
      for (double seconds : new double[]{0, 0.2, 1, 3}) {
        PreviewScope scope = PreviewScope.of(Map.of("time.seconds", seconds));
        Object at;
        try {
          at = new Placed(compiled.x(scope), compiled.y(scope), compiled.z(scope), compiled.scale(scope), compiled.ticks(scope));
        } catch (ExprException failure) {
          at = null;
        }
        vectors.add("motion", java.util.Arrays.asList(motion), "active", compiled.isActive(), "seconds", seconds, "placed", at);
      }
    }
    return List.of(vectors);
  }

  private record Placed(double x, double y, double z, float scale, int ticks) {
  }
}
