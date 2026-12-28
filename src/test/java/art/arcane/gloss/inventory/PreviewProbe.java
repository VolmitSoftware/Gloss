package art.arcane.gloss.inventory;

import art.arcane.gloss.config.components.ComponentData;
import art.arcane.gloss.config.components.DecoComponentData;
import art.arcane.gloss.config.icon.ItemIconData;
import art.arcane.gloss.doc.DocumentParsers;
import art.arcane.gloss.editor.PreviewVectors;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

/** The plugin's chest windows for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(mask(), pages(), toggles());
  }

  private static PreviewVectors mask() {
    PreviewVectors vectors = PreviewVectors.topic("inventory-mask");
    String icon = "\"type\":\"decoration\",\"icon\":{\"type\":\"item\",\"item\":\"minecraft:";
    for (String window : List.of("\"resolution\":\"9x3\",\"mask\":[\"####X####\",\"#.......#\",\"## ?   ##\"]",
      "\"resolution\":\"5x1\",\"mask\":[\"#X.##\"]", "\"resolution\":\"9x1\",\"mask\":[\"    .    \"]")) {
      JsonObject document = JsonParser.parseString("{\"schemaVersion\":1,\"revision\":1,\"title\":\"x\"," + window
        + ",\"keys\":{\"#\":{" + icon + "stone\"}},\"X\":{" + icon + "dirt\"}}},\"slots\":{\"2\":{" + icon + "gold_ingot\"}}},"
        + "\"list\":{\"area\":\".\",\"var\":\"entry\",\"source\":\"['a']\",\"template\":{" + icon + "paper\"}}}}").getAsJsonObject();
      InventoryDoc parsed = DocumentParsers.parseJson("window", document.toString(), InventoryDoc.class);
      Map<String, Object> slots = new TreeMap<>();
      parsed.resolveSlots().forEach((slot, component) -> slots.put(slot.toString(), material(component)));
      vectors.add("document", document, "slots", slots, "list", parsed.listSlots());
    }
    return vectors;
  }

  private static String material(ComponentData component) {
    return ((ItemIconData) ((DecoComponentData) component).iconData()).materialType().getKey().toString();
  }

  private static PreviewVectors pages() {
    PreviewVectors vectors = PreviewVectors.topic("inventory-pages");
    for (int entries : new int[]{0, 1, 7, 8, 14, 15}) {
      List<Object> source = new ArrayList<>();
      for (int entry = 0; entry < entries; entry++) {
        source.add((double) entry);
      }
      for (int pageSize : new int[]{0, 7}) {
        for (int page : new int[]{0, 1, 5}) {
          for (String target : new String[]{"next", "PREV", " 1 ", "9", "-2", "end", null}) {
            int next = InventoryPager.target(target, page, entries, pageSize);
            vectors.add("entries", entries, "pageSize", pageSize, "page", page, "target", target,
              "pages", InventoryPager.pages(entries, pageSize), "next", next,
              "shown", InventoryPager.page(source, next, pageSize));
          }
        }
      }
    }
    return vectors;
  }

  private static PreviewVectors toggles() {
    PreviewVectors vectors = PreviewVectors.topic("inventory-toggle");
    InventoryToggleState states = new InventoryToggleState();
    List<Object> steps = new ArrayList<>();
    String[][] moves = {{"flip", "4", "", "", ""}, {"resolve", "4", "a", "false", "true"}, {"flip", "4", "", "", ""},
      {"resolve", "4", "a", "false", "true"}, {"resolve", "4", "a", "true", "true"}, {"flip", "4", "", "", ""},
      {"resolve", "4", "b", "false", "true"}, {"resolve", "5", "b", "false", "false"}, {"flip", "5", "", "", ""},
      {"clear", "4", "", "", ""}, {"resolve", "4", "b", "false", "false"}};
    for (String[] move : moves) {
      int slot = Integer.parseInt(move[1]);
      switch (move[0]) {
        case "flip" -> states.flip(false, slot);
        case "clear" -> states.clear();
        default -> states.resolve(false, slot, move[2], move[3].equals("true"), () -> move[4].equals("true"));
      }
      steps.add(new Step(move[0], slot, move[2], move[3].equals("true"), move[4].equals("true"), states.current(false, slot),
        states.current(true, slot)));
    }
    return vectors.add("steps", steps);
  }

  private record Step(String move, int slot, String binding, boolean dynamic, boolean initial, boolean value, boolean listed) {
  }
}
