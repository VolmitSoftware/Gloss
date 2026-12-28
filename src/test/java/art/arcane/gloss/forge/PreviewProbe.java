package art.arcane.gloss.forge;

import art.arcane.gloss.editor.PreviewScope;
import art.arcane.gloss.editor.PreviewVectors;
import art.arcane.gloss.expr.ExprException;
import art.arcane.gloss.expr.ExprFunctionRegistry;
import art.arcane.gloss.expr.ExprScope;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;

/** The plugin's pixel and glyph functions for the web editor's comparison. */
public final class PreviewProbe {
  private static final String FIRST = """
    {"schemaVersion":1,"revision":1,"namespace":"gloss","font":"glyphs","glyphs":[
      {"id":"coin","image":"icons/coin.png","height":8,"ascent":7,"fallback":"$","width":9},
      {"id":"bar","image":"hud/bar.png","height":8,"ascent":7,"frames":4,"fallback":"|"},
      {"id":"lost","image":"icons/lost.png","height":12,"ascent":7}],
     "space":{"enabled":true,"range":[-16,16]},
     "overlays":[{"id":"hudframe","image":"hud/frame.png","height":64,"ascent":60,"anchor":"bottom"}]}
    """;
  private static final String SECOND = """
    {"schemaVersion":1,"revision":1,"namespace":"hud","font":"labels","glyphs":[
      {"id":"badge","image":"badge.png","height":9,"emoji":"star"}],"space":{"enabled":true,"range":[-2,24]}}
    """;
  private static final Map<String, int[]> SIZES = Map.of("icons/coin.png", new int[]{16, 16},
    "hud/bar.png", new int[]{32, 8}, "hud/frame.png", new int[]{128, 64}, "badge.png", new int[]{20, 16});

  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    GlyphRegistry glyphs = GlyphRegistry.build(Map.of("brand", GlyphDoc.parse("brand.json", FIRST),
      "hud", GlyphDoc.parse("hud.json", SECOND)), ledger(), SIZES::get);
    GlyphRegistry plain = GlyphRegistry.build(Map.of("only", GlyphDoc.parse("only.json", """
      {"schemaVersion":1,"revision":1,"glyphs":[{"id":"dot","image":"dot.png","height":5}],"space":{"enabled":false}}
      """)), ledger(), SIZES::get);
    return List.of(registry(glyphs, plain), widths(glyphs), calls(glyphs, plain));
  }

  private static GlyphLedger ledger() {
    try {
      Path folder = Files.createTempDirectory("glyphs");
      folder.toFile().deleteOnExit();
      return GlyphLedger.load(folder.resolve("ledger.json"), GlyphLedger.DEFAULT_BASE);
    } catch (IOException failure) {
      throw new UncheckedIOException(failure);
    }
  }

  private static PreviewVectors registry(GlyphRegistry glyphs, GlyphRegistry plain) {
    PreviewVectors vectors = PreviewVectors.topic("glyph-registry");
    vectors.add("documents", documents(), "sizes", sizes(), "namespace", glyphs.namespace(), "font", glyphs.font(),
      "glyphs", glyphs.all(), "spaces", glyphs.spaces(), "emoji", glyphs.emojiMappings());
    vectors.add("documents", Map.of("only", com.google.gson.JsonParser.parseString("""
      {"glyphs":[{"id":"dot","image":"dot.png","height":5}],"space":{"enabled":false}}
      """)), "sizes", sizes(), "namespace", plain.namespace(), "font", plain.font(), "glyphs", plain.all(),
      "spaces", plain.spaces(), "emoji", plain.emojiMappings());
    return vectors;
  }

  private static Map<String, Object> documents() {
    return Map.of("brand", com.google.gson.JsonParser.parseString(FIRST), "hud",
      com.google.gson.JsonParser.parseString(SECOND));
  }

  private static Map<String, Object> sizes() {
    Map<String, Object> sizes = new java.util.TreeMap<>();
    for (Map.Entry<String, int[]> size : SIZES.entrySet()) {
      sizes.put(size.getKey(), List.of(size.getValue()[0], size.getValue()[1]));
    }
    return sizes;
  }

  private static PreviewVectors widths(GlyphRegistry glyphs) {
    PreviewVectors vectors = PreviewVectors.topic("pixel-width");
    FontMetrics metrics = FontMetrics.load();
    metrics.replaceDeclared(glyphs.declaredWidths());
    for (String text : List.of("", "Hello", "&lBold&r not", "\u00a7lBold\u00a7cred", "&#ff0000hex", "&x&f&f&0&0&0&0six",
      "&xno", "&#12zz", "&", "<bold>fat</bold> thin", "<gradient:#ff0000:#00ff00>abc</gradient>", "<#aabbcc>c", "a < b > c",
      "<b>x<reset>y", "</b>z", "<", "<>", "<!italic>q", "< b>", "\u00e4\u00f6\u00fc", "\u6f22\u5b57", "\uD83D\uDE00", "\u2726",
      "il|.,:;'!", "@~", glyphs.glyph("coin").orElseThrow().character())) {
      vectors.add("text", text, "width", metrics.width(text));
    }
    return vectors;
  }

  private static PreviewVectors calls(GlyphRegistry glyphs, GlyphRegistry plain) {
    PreviewVectors vectors = PreviewVectors.topic("pixel-functions");
    for (boolean spaces : new boolean[]{true, false}) {
      GlyphRegistry registry = spaces ? glyphs : plain;
      FontMetrics metrics = FontMetrics.load();
      metrics.replaceDeclared(registry.declaredWidths());
      LayoutFunctions layout = new LayoutFunctions(() -> registry, metrics);
      ExprFunctionRegistry functions = new ExprFunctionRegistry();
      layout.register(functions);
      new PixelFunctions(metrics, () -> layout).register(functions);
      for (Boolean loaded : new Boolean[]{true, false, null}) {
        ExprScope scope = PreviewScope.of(loaded == null ? Map.of() : Map.of("pack.loaded", loaded));
        call(vectors, functions, scope, spaces, loaded, "glyph", "coin");
        call(vectors, functions, scope, spaces, loaded, "glyph", "badge");
        call(vectors, functions, scope, spaces, loaded, "glyph", "gone");
        call(vectors, functions, scope, spaces, loaded, "glyph", 4D);
        call(vectors, functions, scope, spaces, loaded, "overlay", "hudframe");
        call(vectors, functions, scope, spaces, loaded, "overlay", "coin");
        call(vectors, functions, scope, spaces, loaded, "shift", -5D);
        call(vectors, functions, scope, spaces, loaded, "shift", 0D);
        call(vectors, functions, scope, spaces, loaded, "shift", 60D);
        call(vectors, functions, scope, spaces, loaded, "shift", -40D);
        call(vectors, functions, scope, spaces, loaded, "shift", 1.5D);
        call(vectors, functions, scope, spaces, loaded, "shift", 5000D);
        call(vectors, functions, scope, spaces, loaded, "at", 20D, "Hi");
        call(vectors, functions, scope, spaces, loaded, "at", -3D, "&lWide");
        call(vectors, functions, scope, spaces, loaded, "meter", "bar", 1D, 4D);
        call(vectors, functions, scope, spaces, loaded, "meter", "bar", 9D, 4D);
        call(vectors, functions, scope, spaces, loaded, "meter", "bar", -2D, 4D);
        call(vectors, functions, scope, spaces, loaded, "meter", "bar", 1D, 0D);
        call(vectors, functions, scope, spaces, loaded, "meter", "gone", 1D, 2D);
        call(vectors, functions, scope, spaces, loaded, "px", "Hello");
        call(vectors, functions, scope, spaces, loaded, "pxWidth", "&lHello");
        call(vectors, functions, scope, spaces, loaded, "pxPad", "Hello", 40D);
        call(vectors, functions, scope, spaces, loaded, "pxPad", "Hello", 4D);
        call(vectors, functions, scope, spaces, loaded, "pxPad", "Hello", 4.5D);
        call(vectors, functions, scope, spaces, loaded, "pxPad", "Hello", -1D);
        call(vectors, functions, scope, spaces, loaded, "pxAlign", "Hi", 31D, "Left");
        call(vectors, functions, scope, spaces, loaded, "pxAlign", "Hi", 31D, "right");
        call(vectors, functions, scope, spaces, loaded, "pxAlign", "Hi", 31D, "center");
        call(vectors, functions, scope, spaces, loaded, "pxAlign", "Hi", 31D, "middle");
        call(vectors, functions, scope, spaces, loaded, "pxAlign", "Hi", 31D, "edge");
        call(vectors, functions, scope, spaces, loaded, "column", List.of("Name", 12D, 1.5D, true),
          List.of(40D, 30D, 20D, 30D), List.of("left", "right"));
        call(vectors, functions, scope, spaces, loaded, "column", List.of("a", "b"), List.of(40D), List.of());
        call(vectors, functions, scope, spaces, loaded, "column", List.of("a"), List.of("wide"), List.of());
        call(vectors, functions, scope, spaces, loaded, "column", List.of(List.of()), List.of(10D), List.of());
      }
    }
    return vectors;
  }

  private static void call(PreviewVectors vectors, ExprFunctionRegistry functions, ExprScope scope, boolean spaces,
                           Boolean loaded, String name, Object... args) {
    Object result;
    try {
      result = functions.call(scope, name, List.of(args));
    } catch (ExprException failure) {
      result = null;
    }
    vectors.add("spaces", spaces, "loaded", loaded, "name", name, "args", List.of(args), "result", result);
  }
}
