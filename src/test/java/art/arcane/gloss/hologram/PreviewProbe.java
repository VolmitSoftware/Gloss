package art.arcane.gloss.hologram;

import art.arcane.gloss.api.HologramBox;
import art.arcane.gloss.api.HologramPresentation;
import art.arcane.gloss.api.IconArgbColor;
import art.arcane.gloss.condition.ShowCondition;
import art.arcane.gloss.doc.DocumentParsers;
import art.arcane.gloss.editor.PreviewLooks;
import art.arcane.gloss.editor.PreviewScope;
import com.google.gson.JsonObject;
import art.arcane.gloss.editor.PreviewVectors;
import art.arcane.gloss.packets.PacketEventsStub;
import art.arcane.gloss.text.TextDisplayLayout;
import org.bukkit.map.MapFont;
import org.bukkit.map.MinecraftFont;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;

/** The plugin's hologram layout for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(font(), rows(), box(), pages(), range(), presentation(), looks());
  }

  private static PreviewVectors font() {
    Map<Integer, Integer> widths = new TreeMap<>();
    for (int letter = 0; letter <= Character.MAX_VALUE; letter++) {
      MapFont.CharacterSprite glyph = MinecraftFont.Font.getChar((char) letter);
      if (glyph != null) {
        widths.put(letter, glyph.getWidth());
      }
    }
    return PreviewVectors.topic("font-widths").add("widths", widths);
  }

  private static PreviewVectors rows() {
    PreviewVectors vectors = PreviewVectors.topic("hologram-rows");
    PacketEventsStub.install();
    try {
      NativeEntityDimensionsFixture.install();
      rows(vectors);
    } finally {
      PacketEventsStub.uninstall();
    }
    return vectors;
  }

  private static void rows(PreviewVectors vectors) {
    place(vectors, 1F, "\"one\"", "\"two\\nthree\"", "\"\"");
    place(vectors, 1F, "\"name\"", "{\"block\":\"minecraft:stone\"}", "\"below\"");
    place(vectors, 0.7F, "{\"block\":\"minecraft:stone\",\"scale\":0.7}", "{\"head\":\"Steve\",\"scale\":1.4}");
    place(vectors, 2.5F, "{\"text\":\"big\",\"scale\":2.5}", "{\"text\":\"a\\nb\\nc\",\"scale\":0.4}", "\"plain\"");
    place(vectors, 0.3F, "{\"block\":\"minecraft:dirt\",\"scale\":0.05}", "{\"text\":\"tiny\",\"scale\":0.02}");
    place(vectors, 1F, "\"above\"", "{\"entity\":\"minecraft:chicken\"}", "{\"entity\":\"minecraft:cow\",\"scale\":0.5}",
      "{\"entity\":\"minecraft:pig\",\"scale\":40}", "{\"entity\":\"minecraft:pig\",\"scale\":0.02}");
  }

  private static void place(PreviewVectors vectors, float textScaleY, String... lines) {
    HologramDoc document = DocumentParsers.parseJson("rows", """
      {"schemaVersion":%d,"revision":1,"anchor":{"world":"world","position":[0,64,0]},"lines":[%s]}
      """.formatted(HologramDoc.CURRENT_SCHEMA_VERSION, String.join(",", lines)), HologramDoc.class);
    List<Object> placed = new ArrayList<>();
    for (HologramRows row : HologramRows.of(document.lines(), textScaleY)) {
      HologramLine line = row.line();
      placed.add(new Placed(HologramLineRenderer.rows(line, textScaleY), row.height(), row.centerY(),
        line.isText() ? 0D : HologramLineRenderer.objectHeight(line)));
    }
    vectors.add("textScaleY", textScaleY, "lines", com.google.gson.JsonParser.parseString("[" + String.join(",", lines) + "]"),
      "placed", placed);
  }

  private record Placed(int rows, double height, double centerY, double objectHeight) {
  }

  private static PreviewVectors box() {
    PreviewVectors vectors = PreviewVectors.topic("hologram-box");
    HologramBox standard = new HologramBox(true, null, null, null, null);
    HologramBox wide = new HologramBox(true, 8, 3, IconArgbColor.TRANSPARENT, null);
    HologramBox bare = new HologramBox(true, 0, 0, null, null);
    HologramBox unseen = new HologramBox(true, 2, 2, null, IconArgbColor.TRANSPARENT);
    String[] texts = {"", "iii", "WWW", "\u00a7lWWW", "\u00a7lbold\u00a7cplain \u00a7lagain\u00a7r end",
      "\u00a7x\u00a7f\u00a7f\u00a70\u00a70\u00a70\u00a70Hex", "iii\nWWW", "a\r\nb\rc\u2028d\u2029e", "tab\tgone",
      "Ünïcödé ß Žluť", "漢字 \u2726 \uD83D\uDE00", "trailing \u00a7", "\u00a7oslanted\u00a7n line"};
    for (String text : texts) {
      measure(vectors, text, TextDisplayLayout.FULL_WIDTH, standard);
    }
    measure(vectors, "one two three four five", 40, standard);
    measure(vectors, "a verylongwordthatcannotbreak b", 40, wide);
    measure(vectors, "ends with space at the edge ", 30, bare);
    measure(vectors, "Health\nArmor", TextDisplayLayout.FULL_WIDTH, unseen);
    return vectors;
  }

  private static void measure(PreviewVectors vectors, String text, int lineWidth, HologramBox box) {
    HologramBoxLayout layout = HologramBoxLayout.measure(text, lineWidth, box);
    vectors.add("text", text, "lineWidth", lineWidth, "padding", box.padding(), "borderWidth", box.borderWidth(),
      "background", box.backgroundArgb().hex(), "border", box.borderArgb().hex(), "layout", layout,
      "parts", layout.parts(box));
  }

  private static PreviewVectors pages() {
    PreviewVectors vectors = PreviewVectors.topic("hologram-pages");
    List<HologramPage> pages = List.of(page("first"), page("second"), page("Third"));
    String[][] steps = {{null, "next"}, {"first", "NEXT"}, {"Third", "next"}, {null, "prev"}, {"second", "prev"},
      {"gone", "next"}, {"first", "Third"}, {"first", " second "}, {"first", "third"}, {"first", ""}, {"first", null}};
    for (String[] step : steps) {
      vectors.add("pages", List.of("first", "second", "Third"), "current", step[0], "target", step[1],
        "page", HologramPage.resolve(pages, step[0], step[1]));
    }
    vectors.add("pages", List.of(), "current", null, "target", "next", "page",
      HologramPage.resolve(List.of(), null, "next"));
    return vectors;
  }

  private static HologramPage page(String id) {
    return new HologramPage(id, List.of(HologramLine.text(id)), ShowCondition.ALWAYS);
  }

  private static PreviewVectors range() {
    PreviewVectors vectors = PreviewVectors.topic("hologram-range");
    for (double blocks : new double[]{0, 16, 48, 64, 100, 256}) {
      vectors.add("blocks", blocks, "multiplier", HologramMath.viewRangeMultiplier(blocks));
    }
    return vectors;
  }

  private static PreviewVectors presentation() {
    PreviewVectors vectors = PreviewVectors.topic("hologram-presentation");
    double[][] given = {{1, 1, 1, 0, 0, 0, 1}, {-1, 20, 0.5, 370, -30, 720, 1.5},
      {Double.NaN, Double.POSITIVE_INFINITY, 16, Double.NaN, -360, 359.5, Double.NaN}, {0, 0, 0, -725, 1, 2, -0.2}};
    for (double[] values : given) {
      vectors.add("given", values, "shown", new HologramPresentation(values[0], values[1], values[2], values[3],
        values[4], values[5], values[6]));
    }
    return vectors;
  }

  private static PreviewVectors looks() {
    PreviewVectors vectors = PreviewVectors.topic("hologram-looks");
    JsonObject document = PreviewLooks.document("{\"schemaVersion\":" + HologramDoc.CURRENT_SCHEMA_VERSION
      + ",\"revision\":1,\"anchor\":{\"world\":\"world\",\"position\":[0,64,0]},\"lines\":[\"x\"],<looks>}", "\"presentation\":{}");
    HologramDoc hologram = DocumentParsers.parseJson("looks", document.toString(), HologramDoc.class);
    List<HologramLook> looks = HologramLook.of(hologram.variants());
    PreviewLooks.add(vectors, "", document, scope -> {
      HologramDoc.Variant shown = HologramLook.select(looks, condition -> condition.matches(scope, PreviewScope.IGNORED));
      return shown == null ? "" : shown.id();
    });
    return vectors;
  }
}
