package art.arcane.gloss.api;

import art.arcane.gloss.editor.PreviewVectors;

import java.util.List;

/** The plugin's health bar for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(bar(), number());
  }

  private static PreviewVectors bar() {
    PreviewVectors vectors = PreviewVectors.topic("health-bar");
    HealthBarStyle standard = HealthBarStyle.DEFAULTS;
    HealthBarStyle own = new HealthBarStyle("#", "-", "&2", "&6", "&4", "&d", "&7", 0.8D, 0.9D, 3);
    HealthBarStyle odd = new HealthBarStyle("*", null, null, null, null, null, null, Double.NaN, -1D, 9);
    double[][] healths = {{20, 20, 20}, {10, 20, 20}, {9.9, 20, 12}, {5, 20, 5}, {4.99, 20, 30}, {0, 20, 0},
      {0.1, 20, 0.1}, {25, 20, 25}, {-3, 20, 2}, {5, 0, 5}, {16, 20, 15}, {18, 20, 18}};
    for (HealthBarStyle style : List.of(standard, own, odd)) {
      for (double[] health : healths) {
        bar(vectors, style, 10, health);
      }
    }
    bar(vectors, standard, 0, healths[1]);
    bar(vectors, standard, 60, healths[2]);
    bar(vectors, standard, 3, healths[2]);
    return vectors;
  }

  private static void bar(PreviewVectors vectors, HealthBarStyle style, int segments, double[] health) {
    vectors.add("style", style, "segments", segments, "health", health[0], "maximum", health[1], "previous", health[2],
      "bar", style.render(segments, health[0], health[1], health[2]));
  }

  private static PreviewVectors number() {
    PreviewVectors vectors = PreviewVectors.topic("health-number");
    double[] values = {0, 20, 19.95, 0.05, 0.15, 0.25, 1.005, 12.35, -0.04, -0.05, 100, 1e7, 1234567.891,
      Double.NaN, Double.NEGATIVE_INFINITY};
    for (int decimals : new int[]{0, 1, 2, 3, 6}) {
      HealthBarStyle style = new HealthBarStyle(null, null, null, null, null, null, null, null, null, decimals);
      for (double value : values) {
        vectors.add("decimals", decimals, "value", value, "text", style.number(value));
      }
    }
    return vectors;
  }
}
