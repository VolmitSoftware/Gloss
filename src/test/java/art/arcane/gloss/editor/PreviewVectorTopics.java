package art.arcane.gloss.editor;

import java.util.ArrayList;
import java.util.List;

/** Every topic the web editor's drawing is compared with, one probe per package of the plugin. */
final class PreviewVectorTopics {
  private PreviewVectorTopics() {
  }

  static List<PreviewVectors> all() {
    List<PreviewVectors> topics = new ArrayList<>();
    topics.addAll(art.arcane.gloss.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.animation.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.api.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.beam.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.behavior.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.board.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.bubble.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.chat.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.config.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.connection.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.drop.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.emoji.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.forge.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.glow.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.hologram.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.indicator.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.inventory.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.leaderboard.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.marker.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.menu.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.menu.components.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.menu.icon.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.motd.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.names.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.nameplate.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.nametag.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.panel.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.particle.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.preview.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.preview.doc.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.service.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.sky.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.surface.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.tab.PreviewProbe.topics());
    topics.addAll(art.arcane.gloss.waypoint.PreviewProbe.topics());
    return topics;
  }
}
