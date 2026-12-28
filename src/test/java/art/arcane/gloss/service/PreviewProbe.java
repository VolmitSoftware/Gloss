package art.arcane.gloss.service;

import art.arcane.gloss.GlossConfig;
import art.arcane.gloss.editor.PreviewVectors;

import java.util.List;

public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    PreviewVectors topic = PreviewVectors.topic("distance-tiers");
    BudgetedVisibilityGovernor governor = new BudgetedVisibilityGovernor(() -> GlossConfig.current().visibility());
    for (VisibilityGovernor.Surface surface : VisibilityGovernor.Surface.values()) {
      for (double distance : new double[] {0, 31.9, 32, 32.1, 64, 64.1, 128, 128.1}) {
        topic.add("surface", surface, "distance", distance, "tier", governor.tier(null, surface, distance * distance));
      }
    }
    topic.add("surface", "MENU", "distance", "NaN", "tier",
        governor.tier(null, VisibilityGovernor.Surface.MENU, Double.NaN));
    return List.of(topic);
  }
}
