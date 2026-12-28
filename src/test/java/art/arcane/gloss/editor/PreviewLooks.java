package art.arcane.gloss.editor;

import art.arcane.gloss.expr.ExprScope;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;

import java.util.Map;
import java.util.function.Function;

/** The same five looks for every kind: equal priorities, one that is never true, one whose condition fails. */
public final class PreviewLooks {
  private static final String[][] LOOKS = {{"b", "5", "viewer.health > 10"}, {"a", "5", "viewer.health > 10"},
    {"never", "90", "false"}, {"failing", "80", "1 / (viewer.health - 4) < -0.4"}, {"low", "-1", "viewer.health > 2"}};

  private PreviewLooks() {
  }

  /** The document with its looks; {@code <looks>} takes the list and {@code <id>} in a look its own id. */
  public static JsonObject document(String document, String look) {
    StringBuilder looks = new StringBuilder("\"variants\":[");
    for (int index = 0; index < LOOKS.length; index++) {
      looks.append(index == 0 ? "" : ",").append("{\"id\":\"").append(LOOKS[index][0]).append("\",\"priority\":")
        .append(LOOKS[index][1]).append(",\"when\":\"").append(LOOKS[index][2]).append("\",")
        .append(look.replace("<id>", LOOKS[index][0])).append('}');
    }
    return JsonParser.parseString(document.replace("<looks>", looks.append(']'))).getAsJsonObject();
  }

  /** One case per health; {@code look} names the shown look, or the base with an empty text. */
  public static void add(PreviewVectors vectors, String part, JsonObject document, Function<ExprScope, String> look) {
    for (double health : new double[]{20, 4, 3, 1}) {
      vectors.add("part", part, "document", document, "health", health,
        "look", look.apply(PreviewScope.of(Map.of("viewer.health", health))));
    }
  }
}
