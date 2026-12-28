package art.arcane.gloss.preview.doc;

import art.arcane.gloss.editor.PreviewVectors;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.lang.reflect.Proxy;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
import org.bukkit.Material;
import org.bukkit.entity.ChestBoat;
import org.bukkit.entity.Donkey;
import org.bukkit.entity.Entity;
import org.bukkit.entity.EntityType;
import org.bukkit.entity.Pig;
import org.bukkit.entity.minecart.HopperMinecart;
import org.bukkit.entity.minecart.PoweredMinecart;
import org.bukkit.entity.minecart.SpawnerMinecart;
import org.bukkit.entity.minecart.StorageMinecart;

/** Which card the plugin shows for a block, for the web editor's comparison. */
public final class PreviewProbe {
  private static final String CARD = ",\"elements\":[{\"type\":\"cell\",\"x\":0,\"y\":0,\"size\":4,\"color\":\"#FFFFFFFF\"}]}";
  private static final Map<String, String> OWN = Map.ofEntries(
    Map.entry("aa_exact", "{\"match\":{\"blocks\":[\"minecraft:barrel\"],\"priority\":0}"),
    Map.entry("bb_exact", "{\"match\":{\"blocks\":[\"barrel\"],\"priority\":0}"),
    Map.entry("cc_glob", "{\"match\":{\"blocks\":[\"*_shulker_box\",\"bar*\"],\"priority\":0}"),
    Map.entry("dd_strong", "{\"match\":{\"blocks\":[\"*hopper\"],\"priority\":50}"),
    Map.entry("ee_glob", "{\"match\":{\"blocks\":[\"craf*\",\"lec*\"],\"entities\":[\"*_minecart\"]}"),
    Map.entry("ff_glob", "{\"match\":{\"blocks\":[\"*ern\"],\"entities\":[\"donkey\"]}"),
    Map.entry("gg_look", "{\"match\":{},\"variants\":[{\"blocks\":[\"crafter\"],\"entities\":[\"spawner_minecart\"],\"vars\":{\"kind\":\"look\"}}]"),
    Map.entry("hh_exact", "{\"match\":{\"blocks\":[\"crafter\"],\"vars\":{\"kind\":\"plain\"}}"),
    Map.entry("ii_holder", "{\"match\":{\"special\":\"anyInventoryHolder\",\"priority\":60}"),
    Map.entry("zz_locked", "{\"match\":{\"special\":\"locked\",\"priority\":3}"));

  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    PreviewVectors vectors = PreviewVectors.topic("card-choice");
    try {
      Path folder = Files.createTempDirectory("previews");
      Path previews = Files.createDirectories(folder.resolve("previews"));
      for (Map.Entry<String, String> own : OWN.entrySet()) {
        Files.writeString(previews.resolve(own.getKey() + ".json"), own.getValue() + CARD);
      }
      PreviewDocumentRegistry registry = new PreviewDocumentRegistry(folder.toFile());
      Map<String, JsonObject> documents = new TreeMap<>();
      try (java.util.stream.Stream<Path> files = Files.list(previews)) {
        for (Path file : files.filter(path -> path.toString().endsWith(".json")).toList()) {
          JsonObject document = JsonParser.parseString(Files.readString(file)).getAsJsonObject();
          JsonObject reduced = new JsonObject();
          for (String key : List.of("match", "vars", "variants")) {
            if (document.has(key)) {
              reduced.add(key, document.get(key));
            }
          }
          documents.put(file.getFileName().toString().replace(".json", ""), reduced);
        }
      }
      vectors.add("documents", documents);
      for (Material material : List.of(Material.BARREL, Material.CHEST, Material.TRAPPED_CHEST, Material.HOPPER, Material.FURNACE,
        Material.BLAST_FURNACE, Material.SMOKER, Material.RED_SHULKER_BOX, Material.SHULKER_BOX, Material.BEEHIVE, Material.STONE,
        Material.ENDER_CHEST, Material.JUKEBOX, Material.DROPPER, Material.CRAFTER, Material.WATER_CAULDRON, Material.LECTERN)) {
        CompiledPreviewDocument.Resolved resolved = registry.forBlock(material);
        vectors.add("block", material.getKey().toString(), "card", name(resolved), "vars", resolved == null ? null : resolved.vars());
      }
      entity(vectors, registry, EntityType.CHEST_MINECART, StorageMinecart.class);
      entity(vectors, registry, EntityType.HOPPER_MINECART, HopperMinecart.class);
      entity(vectors, registry, EntityType.FURNACE_MINECART, PoweredMinecart.class);
      entity(vectors, registry, EntityType.SPAWNER_MINECART, SpawnerMinecart.class);
      entity(vectors, registry, EntityType.OAK_CHEST_BOAT, ChestBoat.class);
      entity(vectors, registry, EntityType.DONKEY, Donkey.class);
      entity(vectors, registry, EntityType.PIG, Pig.class);
      vectors.add("special", "locked", "card", name(registry.special("locked")));
      vectors.add("special", "gone", "card", name(registry.special("gone")));
    } catch (IOException failure) {
      throw new UncheckedIOException(failure);
    }
    return List.of(vectors);
  }

  private static void entity(PreviewVectors vectors, PreviewDocumentRegistry registry, EntityType type, Class<? extends Entity> kind) {
    Entity entity = (Entity) Proxy.newProxyInstance(kind.getClassLoader(), new Class<?>[]{kind},
      (proxy, method, arguments) -> method.getName().equals("getType") ? type : null);
    CompiledPreviewDocument.Resolved resolved = registry.forEntity(entity);
    vectors.add("entity", type.getKey().toString(),
      "holder", PreviewDocumentRegistry.isBoundedHolder(entity), "card", name(resolved), "vars", resolved == null ? null : resolved.vars());
  }

  private static String name(CompiledPreviewDocument.Resolved resolved) {
    return resolved == null ? null : resolved.doc().name().replace(".json", "");
  }
}
