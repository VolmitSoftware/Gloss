package art.arcane.gloss.editor;

import net.kyori.adventure.text.Component;
import net.kyori.adventure.text.TextComponent;
import net.kyori.adventure.text.format.Style;
import net.kyori.adventure.text.format.TextDecoration;

import java.util.ArrayList;
import java.util.List;

/** A component as a reader sees it: pieces of text with their colour and formats. */
public final class PreviewText {
  private PreviewText() {
  }

  public static List<Object> runs(Component component) {
    List<Object> runs = new ArrayList<>();
    collect(component, Style.empty(), runs);
    return runs;
  }

  private static void collect(Component component, Style inherited, List<Object> runs) {
    Style style = component.style().merge(inherited, Style.Merge.Strategy.IF_ABSENT_ON_TARGET);
    if (component instanceof TextComponent text && !text.content().isEmpty()) {
      StringBuilder formats = new StringBuilder();
      for (TextDecoration decoration : List.of(TextDecoration.BOLD, TextDecoration.ITALIC, TextDecoration.UNDERLINED,
        TextDecoration.STRIKETHROUGH, TextDecoration.OBFUSCATED)) {
        formats.append(style.hasDecoration(decoration) ? decoration.name().charAt(0) : "");
      }
      String color = style.color() == null ? null : style.color().asHexString();
      if (!runs.isEmpty() && runs.getLast() instanceof Run last && last.formats().contentEquals(formats)
        && java.util.Objects.equals(last.color(), color)) {
        runs.set(runs.size() - 1, new Run(last.text() + text.content(), color, last.formats()));
      } else {
        runs.add(new Run(text.content(), color, formats.toString()));
      }
    }
    for (Component child : component.children()) {
      collect(child, style, runs);
    }
  }

  /** {@code formats} has the first letter of each format that applies: B, I, U, S and O. */
  private record Run(String text, String color, String formats) {
  }
}
