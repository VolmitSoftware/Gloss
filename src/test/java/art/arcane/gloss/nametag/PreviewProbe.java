package art.arcane.gloss.nametag;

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

/** Which name tag and which look of it the plugin shows, for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    PreviewVectors looks = PreviewVectors.topic("nametag-looks");
    JsonObject document = PreviewLooks.document("""
      {"schemaVersion":1,"revision":1,"presentation":{"prefix":""},<looks>}
      """, "\"presentation\":{\"prefix\":\"<id>\"}");
    NametagRuntime runtime = runtime("own", document);
    PreviewLooks.add(looks, "", document,
      scope -> runtime.profile(scope, PreviewScope.IGNORED).presentation().prefix());

    PreviewVectors choice = PreviewVectors.topic("nametag-choice");
    Map<String, JsonObject> documents = new TreeMap<>(Map.of(
      "zeta", select("{\"priority\":4,\"when\":\"true\"}", ""),
      "alpha", select("{\"priority\":4,\"when\":\"viewer.health > 5\"}", ""),
      "hidden", select("{\"priority\":50,\"when\":\"true\"}", ",\"show\":\"false\""),
      "vip", select("{\"priority\":9,\"when\":\"true\",\"permission\":\"gloss.vip\"}", ""),
      "broken", select("{\"priority\":20,\"when\":\"1 / (viewer.health - 4) > 5\"}", "")));
    for (double health : new double[]{20, 4}) {
      for (Set<String> permissions : List.of(Set.<String>of(), Set.of("gloss.vip"))) {
        choice.add("documents", documents, "health", health, "permissions", permissions, "chosen",
          NametagRuntime.pick(runtimes(documents), new PreviewScope(Map.of("viewer.health", health), permissions),
            PreviewScope.IGNORED).map(NametagRuntime::id).orElse(null));
      }
    }
    return List.of(looks, choice);
  }

  private static JsonObject select(String select, String rest) {
    return JsonParser.parseString("{\"schemaVersion\":1,\"revision\":1,\"presentation\":{\"prefix\":\"x\"},\"select\":"
      + select + rest + "}").getAsJsonObject();
  }

  private static List<NametagRuntime> runtimes(Map<String, JsonObject> documents) {
    List<NametagRuntime> runtimes = new ArrayList<>();
    documents.forEach((id, document) -> runtimes.add(runtime(id, document)));
    return runtimes;
  }

  private static NametagRuntime runtime(String id, JsonObject document) {
    return NametagRuntime.compile(id, DocumentParsers.parseJson(id, document.toString(), NametagDoc.class));
  }
}
