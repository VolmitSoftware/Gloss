package art.arcane.gloss.glow;

import java.util.Comparator;
import java.util.List;

/** The claims on one entity for one viewer, strongest first; the first one is the colour that shows. */
final class GlowChoice {
    private static final Comparator<GlowTag> STRONGEST_FIRST =
        Comparator.comparingInt(GlowTag::priority).reversed().thenComparing(GlowTag::purpose);

    private GlowChoice() {
    }

    static void claim(List<GlowTag> tags, GlowTag tag) {
        tags.removeIf(existing -> existing.purpose().equals(tag.purpose()));
        tags.add(tag);
        tags.sort(STRONGEST_FIRST);
    }

    /** Null when nothing is left to show. */
    static GlowTag shown(List<GlowTag> tags) {
        return tags.isEmpty() ? null : tags.getFirst();
    }

    static boolean expire(List<GlowTag> tags, long nowMs) {
        return tags.removeIf(tag -> tag.expired(nowMs));
    }
}
