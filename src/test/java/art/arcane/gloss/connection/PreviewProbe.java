package art.arcane.gloss.connection;

import art.arcane.gloss.doc.DocumentParsers;
import art.arcane.gloss.editor.PreviewScope;
import art.arcane.gloss.editor.PreviewVectors;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;

import java.util.List;
import java.util.Map;

/** Which announcement the plugin makes when somebody joins or leaves, for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    PreviewVectors vectors = PreviewVectors.topic("connection-lines");
    String looks = """
      "variants":[{"id":"b","priority":5,"when":"viewer.health > 10","presentation":{"text":"b"}},
        {"id":"a","priority":5,"when":"viewer.health > 10","presentation":{"text":"a"}},
        {"id":"never","priority":90,"when":"false","presentation":{"text":"never"}},
        {"id":"failing","priority":80,"when":"1 / (viewer.health - 4) < -0.4","presentation":{"text":""}}]
      """;
    String[] documents = {
      "\"join\":{\"presentation\":{\"text\":\"joined\"}," + looks + "},\"leave\":{\"presentation\":{\"text\":\"left\"}},"
        + "\"firstJoin\":{\"presentation\":{\"text\":\"first\"}}",
      "\"join\":{\"presentation\":{\"text\":\"joined\"},\"show\":\"viewer.health > 5\"},\"leave\":{\"enabled\":false},"
        + "\"firstJoin\":{\"enabled\":false,\"presentation\":{\"text\":\"first\"}}",
      "\"show\":\"viewer.health > 5\",\"join\":{\"presentation\":{\"text\":\"\"}}"};
    for (String rest : documents) {
      JsonObject document = JsonParser.parseString("{\"schemaVersion\":1,\"revision\":1," + rest + "}").getAsJsonObject();
      ConnectionLines lines = ConnectionLines.of(DocumentParsers.parseJson("connections", document.toString(), ConnectionsDoc.class));
      for (double health : new double[]{20, 3}) {
        PreviewScope scope = PreviewScope.of(Map.of("viewer.health", health));
        add(vectors, document, health, "join", lines, lines.joined(false), scope);
        add(vectors, document, health, "firstJoin", lines, lines.joined(true), scope);
        add(vectors, document, health, "leave", lines, lines.leave(), scope);
      }
    }
    return List.of(vectors);
  }

  private static void add(PreviewVectors vectors, JsonObject document, double health, String event, ConnectionLines lines,
                          ConnectionLines.Line line, PreviewScope scope) {
    boolean announced = lines.announces(line, scope, PreviewScope.IGNORED);
    String text = announced ? line.presentation(scope, PreviewScope.IGNORED).text() : null;
    vectors.add("document", document, "health", health, "event", event, "announced", announced, "text", text);
  }
}
