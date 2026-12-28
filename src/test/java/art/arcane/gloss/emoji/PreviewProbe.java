package art.arcane.gloss.emoji;

import art.arcane.gloss.condition.ShowCondition;
import art.arcane.gloss.editor.PreviewVectors;

import java.util.List;
import java.util.Set;

/** The plugin's emoji replacement for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    List<EmojiEntry> entries = List.of(
      entry("heart", "<3", "\u2764", true),
      entry("smile", ":)", "\u263A", true),
      entry("lol", "lol", "\uD83D\uDE02", true),
      entry("a:b", null, "colon", true),
      entry("off", "off", "never", false),
      entry("locked", "locked", "no", true),
      entry("chain", "\u2764\u2764", "\u2766", true),
      entry("accent", "\u00e9t\u00e9", "\u2600", true),
      entry("under", "_x_", "cross", true));
    EmojiReplacer replacer = new EmojiReplacer(entries);
    PreviewVectors vectors = PreviewVectors.topic("emoji-replace");
    for (String text : List.of("", "plain", ":heart: and <3", "lol", "lollipop lol! xlol lol_", ":) :):)", ":a:b:",
      ":off: off", ":locked: locked", "<3<3", "un \u00e9t\u00e9 \u00e9t\u00e9s", ":smile:heart:", "::heart::", ":HEART:",
      "a_x_ _x_b _x_ 1_x_", ":heart:smile:", "<3 :chain:", "lol\u0301 lol")) {
      vectors.add("text", text, "shown", replacer.apply(text, id -> !Set.of("locked").contains(id)));
    }
    return List.of(PreviewVectors.topic("emoji-entries").add("entries", entries.stream()
      .map(entry -> new Written(entry.id(), entry.trigger(), entry.emoji(), entry.enabled())).toList(),
      "locked", List.of("locked")), vectors);
  }

  private static EmojiEntry entry(String id, String trigger, String emoji, boolean enabled) {
    return new EmojiEntry(id, trigger, emoji, enabled, ShowCondition.ALWAYS);
  }

  private record Written(String id, String trigger, String emoji, boolean enabled) {
  }
}
