package art.arcane.gloss.tab;

import art.arcane.gloss.doc.DocumentParsers;
import art.arcane.gloss.editor.PreviewLooks;
import art.arcane.gloss.editor.PreviewScope;
import art.arcane.gloss.editor.PreviewVectors;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/** The plugin's tab list for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(looks(), cells(), sections(), weights());
  }

  private static TablistDoc document(JsonObject document) {
    return DocumentParsers.parseJson("tablist", document.toString(), TablistDoc.class);
  }

  private static PreviewVectors looks() {
    PreviewVectors vectors = PreviewVectors.topic("tab-looks");
    JsonObject header = PreviewLooks.document("""
      {"schemaVersion":%d,"revision":1,"headerFooter":{"enabled":true,"presentation":{"header":"","footer":""},<looks>}}
      """.formatted(TablistDoc.CURRENT_SCHEMA_VERSION), "\"presentation\":{\"header\":\"<id>\",\"footer\":\"\"}");
    TablistRuntime headers = TablistRuntime.compile(document(header));
    PreviewLooks.add(vectors, "headerFooter", header,
      scope -> headers.headerFooter(scope, PreviewScope.IGNORED).presentation().header());
    JsonObject names = PreviewLooks.document("""
      {"schemaVersion":%d,"revision":1,"listNames":{"enabled":true,"presentation":{"format":""},<looks>}}
      """.formatted(TablistDoc.CURRENT_SCHEMA_VERSION), "\"presentation\":{\"format\":\"<id>\"}");
    TablistRuntime listed = TablistRuntime.compile(document(names));
    PreviewLooks.add(vectors, "listNames", names,
      scope -> listed.listName(scope, PreviewScope.IGNORED).presentation().format());
    return vectors;
  }

  private static PreviewVectors cells() {
    PreviewVectors vectors = PreviewVectors.topic("tab-cells");
    for (String layout : List.of("""
      {"enabled":true,"entries":60,"slots":[{"column":0,"row":0,"text":"&6Staff","ping":0},{"column":2,"row":19,"text":"last","skin":"MHF_Question","hat":false,"ping":20000}],
       "sections":[{"id":"all","column":1,"row":2,"columns":2,"rows":3}]}
      """, """
      {"enabled":true,"entries":20,"slots":[{"column":0,"row":4,"text":"only"}]}
      """)) {
      JsonObject document = JsonParser.parseString("{\"schemaVersion\":" + TablistDoc.CURRENT_SCHEMA_VERSION
        + ",\"revision\":1,\"layout\":" + layout + "}").getAsJsonObject();
      TablistLayoutRuntime runtime = TablistLayoutRuntime.compile(document(document).layout());
      List<Object> cells = new ArrayList<>();
      for (int index = 0; index < runtime.size(); index++) {
        cells.add(runtime.cell(index));
      }
      List<Object> sections = new ArrayList<>();
      for (TablistLayoutRuntime.Section section : runtime.sections()) {
        sections.add(section.cells().stream().map(TablistLayoutRuntime.Cell::index).toList());
      }
      vectors.add("document", document, "cells", cells, "sections", sections);
    }
    return vectors;
  }

  private static PreviewVectors sections() {
    PreviewVectors vectors = PreviewVectors.topic("tab-sections");
    List<Joined> players = List.of(player("steve", 1L, 0, "red", 40D), player("Alex", 2L, 5, "blue", 40D),
      player("zed", 3L, 5, "Red", 3D), player("ALEX", -4L, 5, "blue", 90D), player("alex", 5L, 5, "blue", 90D),
      player("bea", 6L, -2, "red", Double.NaN));
    String team = "{\"expression\":\"subject.team\"}";
    String ping = "{\"expression\":\"subject.ping\",\"type\":\"Number\",\"direction\":\"DESCENDING\"}";
    String back = "{\"expression\":\"subject.team\",\"type\":\"text\",\"direction\":\"descending\"}";
    for (String sort : List.of("", team, ping, back, team + "," + ping)) {
      for (int rows : new int[]{1, 4, 6, 9}) {
        fill(vectors, players, rows, "\"overflow\":\"Count\",\"sort\":[" + sort + "]");
        fill(vectors, players, rows, "\"overflowFormat\":\"{count} more\",\"sort\":[" + sort + "]");
      }
      fill(vectors, players, 2, "\"overflow\":\"count\",\"overflowFormat\":\"{count} more, {count}\",\"filter\":\"subject.ping > 5\",\"sort\":["
        + sort + "]");
    }
    return vectors;
  }

  private record Joined(String name, UUID id, int order, Map<String, Object> values) {
  }

  private static Joined player(String name, long id, int order, String team, double ping) {
    return new Joined(name, new UUID(id, 7L), order, Map.of("subject.name", name, "subject.team", team, "subject.ping", ping));
  }

  private static void fill(PreviewVectors vectors, List<Joined> players, int rows, String rest) {
    JsonObject document = JsonParser.parseString("""
      {"schemaVersion":%d,"revision":1,"layout":{"enabled":true,"entries":%d,"sections":[{"id":"all","column":0,"row":0,"columns":1,
       "rows":%d,"format":"{{ subject.name }}",%s}]}}
      """.formatted(TablistDoc.CURRENT_SCHEMA_VERSION, rows, rows, rest)).getAsJsonObject();
    TablistLayoutRuntime.Section section = TablistLayoutRuntime.compile(document(document).layout()).sections().getFirst();
    List<TablistSectionFill.Listed<String>> listed = new ArrayList<>();
    for (Joined player : players) {
      List<Object> keys = section.sortKeys(PreviewScope.of(player.values()), PreviewScope.IGNORED);
      if (keys != null) {
        listed.add(new TablistSectionFill.Listed<>(player.name(), player.name(), player.id(), player.order(), keys));
      }
    }
    TablistSectionFill<String> fill = TablistSectionFill.of(listed, section.sort(), section.cells().size(),
      section.source().countsOverflow());
    vectors.add("document", document, "players", players, "shown", fill.shown().stream().map(TablistSectionFill.Listed::value).toList(),
      "rest", fill.hidden() == 0 ? "" : section.source().overflowText(fill.hidden()));
  }

  private static PreviewVectors weights() {
    PreviewVectors vectors = PreviewVectors.topic("tab-weight");
    for (double weight : new double[]{0, 1.4, 1.5, 2.5, -0.5, -1.5, -1.6, Double.NaN, 1e12, -1e12, Double.POSITIVE_INFINITY}) {
      vectors.add("weight", weight, "order", TablistSortService.listOrder(weight));
    }
    return vectors;
  }
}
