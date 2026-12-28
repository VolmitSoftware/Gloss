package art.arcane.gloss;

import art.arcane.gloss.editor.PreviewVectors;

import java.util.List;

/** The settings a new server starts with, as far as they show, for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    GlossConfig config = GlossConfig.current();
    return List.of(PreviewVectors.topic("server-settings").add("surfaces", config.modules().surfaces(), "markers", config.modules().markers(),
      "waypoints", config.modules().waypoints(), "sky", config.modules().sky(), "nameplates", config.modules().nameplates(), "glow", config.modules().glow(),
      "holograms", config.holograms(), "particles", config.particles(), "bubbles", config.bubbles(), "indicators",
      config.indicators(), "menus", config.menus(), "panels", config.panels(), "text", config.text(),
      "camera", config.modules().camera(), "boards", config.boards(), "tablist", config.tablist()));
  }
}
