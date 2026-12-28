package art.arcane.gloss.behavior;

import art.arcane.gloss.doc.DocumentParsers;
import art.arcane.gloss.editor.PreviewVectors;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import org.bukkit.World;
import org.bukkit.entity.Player;

import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;

/** What starts the entries of a behavior, for the web editor's comparison. */
public final class PreviewProbe {
  private static final List<String> ENTRIES = List.of(
      "'trigger':'join'",
      "'trigger':'chat'",
      "'trigger':'chat','pattern':'(?i)\\\\bgarden\\\\b'",
      "'trigger':'chat','pattern':'^come'",
      "'trigger':'command','name':'warp'",
      "'trigger':'emit','name':'warp'",
      "'trigger':'block_break'",
      "'trigger':'block_break','material':'STONE'",
      "'trigger':'pickup','material':'minecraft:oak_planks'",
      "'trigger':'drop','material':' oak_planks '",
      "'trigger':'region_enter','region':'Spawn'",
      "'trigger':'menu_open'",
      "'trigger':'menu_open','menu':'Shop'",
      "'trigger':'menu_click','menu':'shop','component':'BUY'",
      "'trigger':'menu_click','component':'buy'",
      "'trigger':'inventory_click','menu':'shop','component':'4'",
      "'trigger':'kill'",
      "'trigger':'damage'",
      "'trigger':'death'",
      "'trigger':'world_change'");

  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(accepts(), arguments());
  }

  private static PreviewVectors accepts() {
    PreviewVectors vectors = PreviewVectors.topic("behavior-accepts");
    World world = BehaviorTestSupport.world("world");
    Player player = BehaviorTestSupport.player("Builder", Set.of(), world, 1);
    List<Map.Entry<BehaviorTrigger, TriggerEvent>> events = List.of(
        Map.entry(BehaviorTrigger.JOIN, TriggerEvent.viewer(player)),
        Map.entry(BehaviorTrigger.CHAT, TriggerEvent.chat(player, "come to the Garden")),
        Map.entry(BehaviorTrigger.CHAT, TriggerEvent.chat(player, "gardens welcome")),
        Map.entry(BehaviorTrigger.COMMAND, TriggerEvent.command(player, "warp", Map.of("to", "spawn", "times", 2.0))),
        Map.entry(BehaviorTrigger.COMMAND, TriggerEvent.command(player, "Warp", Map.of())),
        Map.entry(BehaviorTrigger.EMIT, TriggerEvent.emit(player, "warp", Map.of())),
        Map.entry(BehaviorTrigger.BLOCK_BREAK, TriggerEvent.block(player, "minecraft:stone", player.getLocation())),
        Map.entry(BehaviorTrigger.BLOCK_BREAK, TriggerEvent.block(player, "minecraft:dirt", player.getLocation())),
        Map.entry(BehaviorTrigger.PICKUP, TriggerEvent.item(player, "minecraft:oak_planks", 32)),
        Map.entry(BehaviorTrigger.DROP, TriggerEvent.item(player, "minecraft:oak_planks", 1)),
        Map.entry(BehaviorTrigger.REGION_ENTER, TriggerEvent.region(player, "spawn")),
        Map.entry(BehaviorTrigger.MENU_OPEN, TriggerEvent.menu(player, "shop", null)),
        Map.entry(BehaviorTrigger.MENU_OPEN, TriggerEvent.menu(player, "other", null)),
        Map.entry(BehaviorTrigger.MENU_CLICK, TriggerEvent.menu(player, "shop", "buy")),
        Map.entry(BehaviorTrigger.MENU_CLICK, TriggerEvent.menu(player, "shop", "sell")),
        Map.entry(BehaviorTrigger.INVENTORY_CLICK, TriggerEvent.menu(player, "shop", "4")),
        Map.entry(BehaviorTrigger.KILL, TriggerEvent.kill(player, BehaviorTestSupport.zombie(world))),
        Map.entry(BehaviorTrigger.DAMAGE, TriggerEvent.damage(BehaviorTestSupport.zombie(world), player, 3.5, "entity_attack")),
        Map.entry(BehaviorTrigger.DEATH, TriggerEvent.death(player, null, "fall")),
        Map.entry(BehaviorTrigger.WORLD_CHANGE, TriggerEvent.worldChange(player, "world", "world_nether")));
    for (String entry : ENTRIES) {
      JsonObject written = JsonParser.parseString("{" + entry.replace('\'', '"') + ",\"do\":[]}").getAsJsonObject();
      BehaviorDoc doc = DocumentParsers.GSON.fromJson(
          "{\"schemaVersion\":2,\"revision\":1,\"on\":[" + written + "]}", BehaviorDoc.class);
      BehaviorRuntime runtime = BehaviorRuntime.compile("probe", doc);
      BehaviorSubscriptions.Subscription subscription =
          new BehaviorSubscriptions.Subscription(runtime, runtime.entries().getFirst());
      for (Map.Entry<BehaviorTrigger, TriggerEvent> event : events) {
        BehaviorTrigger trigger = event.getKey();
        TriggerEvent told = event.getValue();
        boolean accepted = runtime.entries().getFirst().entry().trigger() == trigger
            && BehaviorDispatcher.accepts(subscription, told);
        vectors.add("entry", written, "trigger", trigger.key(), "args", new TreeMap<>(told.args()), "selector", told.selector(),
            "secondary", told.secondary(), "accepted", accepted);
      }
    }
    return vectors;
  }

  private static PreviewVectors arguments() {
    PreviewVectors vectors = PreviewVectors.topic("behavior-arguments");
    for (String raw : List.of("", "  ", "to=spawn times=2 fast", "a=TRUE b=false c==x =d e=", "speed=1.5e2 name=Ann-Marie")) {
      vectors.add("raw", raw, "parsed", TriggerEvent.parseArguments(raw));
    }
    return vectors;
  }
}
