package art.arcane.gloss.glow;

import art.arcane.gloss.editor.PreviewVectors;

import java.util.ArrayList;
import java.util.List;

public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    PreviewVectors topic = PreviewVectors.topic("glow-choice");
    List<List<GlowTag>> claims = List.of(
        List.of(new GlowTag("quest", 0, "gold", 0), new GlowTag("combat", 10, "red", 900)),
        List.of(new GlowTag("b", 5, "blue", 0), new GlowTag("a", 5, null, 0), new GlowTag("B", 5, "green", 0)),
        List.of(new GlowTag("glow", 50, "aqua", 0), new GlowTag("glow", 1, "AQUA", 0), new GlowTag("x", 2, "red", 400)),
        List.of(new GlowTag("short", 1, "red", 100)));
    for (List<GlowTag> tags : claims) {
      for (long now : new long[] {0, 400, 1000}) {
        List<GlowTag> kept = new ArrayList<>();
        for (GlowTag tag : tags) {
          GlowChoice.claim(kept, tag);
        }
        GlowChoice.expire(kept, now);
        GlowTag shown = GlowChoice.shown(kept);
        topic.add("claims", tags, "nowMs", now, "shown", shown == null ? null : shown.purpose(),
            "color", shown == null ? null : shown.color());
      }
    }
    return List.of(topic);
  }
}
