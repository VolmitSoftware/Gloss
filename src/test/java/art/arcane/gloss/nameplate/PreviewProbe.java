package art.arcane.gloss.nameplate;

import art.arcane.gloss.doc.DocumentParsers;
import art.arcane.gloss.editor.PreviewLooks;
import art.arcane.gloss.editor.PreviewScope;
import art.arcane.gloss.editor.PreviewVectors;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;

/** Which nameplate and which look of it the plugin shows, for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    PreviewVectors looks = PreviewVectors.topic("nameplate-looks");
    JsonObject document = PreviewLooks.document("""
      {"schemaVersion":1,"revision":1,"presentation":{"lines":[{"text":""}]},<looks>}
      """, "\"presentation\":{\"lines\":[{\"text\":\"<id>\"}]}");
    NameplateRuntime runtime = runtime("own", document);
    PreviewLooks.add(looks, "", document, scope -> runtime.presentation(scope).lines().getFirst().text());

    PreviewVectors choice = PreviewVectors.topic("nameplate-choice");
    Map<String, JsonObject> documents = new TreeMap<>(Map.of(
      "zeta", select("{\"priority\":4,\"when\":\"true\"}", ""),
      "alpha", select("{\"priority\":4,\"when\":\"viewer.health > 5\"}", ""),
      "hidden", select("{\"priority\":50,\"when\":\"true\"}", ",\"show\":\"false\""),
      "vip", select("{\"priority\":9,\"when\":\"true\",\"permission\":\"gloss.vip\"}", ""),
      "broken", select("{\"priority\":20,\"when\":\"1 / (viewer.health - 4) > 5\"}", "")));
    for (double health : new double[]{20, 4}) {
      for (Set<String> permissions : List.of(Set.<String>of(), Set.of("gloss.vip"))) {
        NameplateRuntime chosen = NameplateRuntime.select(runtimes(documents),
          new PreviewScope(Map.of("viewer.health", health), permissions));
        choice.add("documents", documents, "health", health, "permissions", permissions,
          "chosen", chosen == null ? null : chosen.id());
      }
    }
    Map<String, JsonObject> none = Map.of("hidden", documents.get("hidden"));
    choice.add("documents", none, "health", 20D, "permissions", List.of(), "chosen",
      NameplateRuntime.select(runtimes(none), PreviewScope.of(Map.of("viewer.health", 20D))));
    return List.of(looks, choice);
  }

  private static JsonObject select(String select, String rest) {
    return JsonParser.parseString("{\"schemaVersion\":1,\"revision\":1,\"presentation\":{\"lines\":[{\"text\":\"\"}]},\"select\":"
      + select + rest + "}").getAsJsonObject();
  }

  private static List<NameplateRuntime> runtimes(Map<String, JsonObject> documents) {
    List<NameplateRuntime> runtimes = new ArrayList<>();
    documents.forEach((id, document) -> runtimes.add(runtime(id, document)));
    return runtimes;
  }

  private static NameplateRuntime runtime(String id, JsonObject document) {
    return new NameplateRuntime(id, DocumentParsers.parseJson(id, document.toString(), NameplateDoc.class));
  }
}
