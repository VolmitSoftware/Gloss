package art.arcane.gloss.names;

import art.arcane.gloss.editor.PreviewVectors;

import java.util.List;

/** The plugin's display names for the web editor's comparison. */
public final class PreviewProbe {
  private static final String DOCUMENT = """
    {"schemaVersion":1,"revision":1,"materials":{"minecraft:DIAMOND_SWORD":"Blade"," Oak_Log ":"Log"},
     "worlds":{"World_Nether":"Below"},"groups":{"vip":""}}
    """;

  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    PreviewVectors cases = PreviewVectors.topic("names-title-case");
    for (String source : List.of("diamond_sword", "minecraft:jack_o_lantern", "carrot_on_a_stick", "the_end",
      "THE_NETHER", "a_and_the", "wind-charge  of  power", " mod:item_with_dash ", "__double__", "", "b:c:d_e",
      "0_items", "ärger_über_ß")) {
      cases.add("source", source, "name", NameFallback.titleCase(source));
    }
    cases.add("source", null, "name", NameFallback.titleCase(null));

    PreviewVectors names = PreviewVectors.topic("names-resolve");
    NamesCatalog standard = new NamesCatalog(NamesDoc.DEFAULTS);
    NamesCatalog own = new NamesCatalog(NamesDoc.parse("names.json", DOCUMENT));
    String[] keys = {"minecraft:diamond_sword", "DIAMOND_SWORD", "oak_log", "jack_o_lantern", "world_nether",
      "World_Nether", "the_end", "minecraft:the_nether", "vip", "", "  "};
    for (NameCategory category : NameCategory.values()) {
      for (String key : keys) {
        names.add("category", category.key(), "key", key, "standard", standard.resolve(category, key),
          "own", own.resolve(category, key));
      }
    }
    return List.of(cases, names);
  }
}
