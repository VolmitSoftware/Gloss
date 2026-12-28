package art.arcane.gloss.editor.sync;

import org.junit.Rule;
import org.junit.Test;
import org.junit.rules.TemporaryFolder;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Map;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

/** Documents that run no console command themselves but give a value to the command of another document. */
public class EditorCommandValuesTest {
  private static final int LIMIT = 64 * 1024 * 1024;
  private static final Map<String, String> FOLDERS = Map.of("hologram", "holograms", "behavior", "behaviors",
      "inventory", "inventories", "menu", "menus");

  @Rule
  public TemporaryFolder folder = new TemporaryFolder();

  private record Doc(String kind, String id, String json) {
    String label() {
      return kind + " " + id;
    }
  }

  private static String console(String command) {
    return "{\"type\":\"command\",\"source\":\"server\",\"command\":\"" + command + "\"}";
  }

  private static Doc behavior(String id, String trigger, String... actions) {
    return new Doc("behavior", id, "{\"schemaVersion\":2,\"revision\":1,\"allowServerCommands\":true,\"on\":[{" + trigger
        + ",\"do\":[" + String.join(",", actions) + "]}]}");
  }

  private static Doc onEmit(String id, String name, String... actions) {
    return behavior(id, "\"trigger\":\"emit\",\"name\":\"" + name + "\"", actions);
  }

  private static Doc hologram(String id, String... actions) {
    String body = EditorWorkspaceFixtures.hologramJson(1L, "Click").strip();
    return new Doc("hologram", id, body.substring(0, body.length() - 1) + ",\"actions\":[" + String.join(",", actions) + "]}");
  }

  private static Doc inventory(String id, String... actions) {
    return new Doc("inventory", id, "{\"schemaVersion\":1,\"revision\":1,\"title\":\"Shop\",\"slots\":{\"4\":{\"type\":\"button\","
        + "\"icon\":{\"type\":\"item\",\"item\":\"minecraft:stone\"},\"actions\":[" + String.join(",", actions) + "]}}}");
  }

  private static Doc menu(String id, String fields, String... actions) {
    return new Doc("menu", id, "{" + fields + "\"components\":[{\"id\":\"buy\",\"offset\":[0,0,0],\"data\":{\"type\":\"button\","
        + "\"actions\":[" + String.join(",", actions) + "]}}]}");
  }

  private EditorWorkspace server(Doc... documents) throws IOException {
    Path data = folder.newFolder().toPath();
    for (Doc document : documents) {
      Path file = data.resolve(FOLDERS.get(document.kind())).resolve(document.id() + ".json");
      Files.createDirectories(file.getParent());
      Files.writeString(file, document.json(), StandardCharsets.UTF_8);
    }
    EditorWorkspace workspace = EditorWorkspaceFixtures.detached(data, LIMIT);
    workspace.refresh();
    return workspace;
  }

  /** What a publisher without publish:commands is refused for: each document and the one whose command reads its value. */
  private static Map<String, String> refused(EditorWorkspace workspace, Doc... documents) throws Exception {
    List<EditorSyncChangeset.DocumentChange> changes = List.of(documents).stream().map((Doc document) ->
        new EditorSyncChangeset.DocumentChange(false, document.kind(), document.id(),
            workspace.view().row(document.kind(), document.id()).map(EditorWorkspace.DocumentRow::hash).orElse(null),
            document.json())).toList();
    EditorSyncChangeset change = new EditorSyncChangeset(changes, List.of());
    try {
      EditorWorkspace.Outcome outcome = workspace.publish("chg_values", change, Map.of(), false);
      assertEquals(outcome.message(), "applied", outcome.status());
      return Map.of();
    } catch (EditorWorkspace.CommandsRefused refused) {
      assertTrue(refused.documents().toString(), refused.documents().containsAll(refused.readBy().keySet()));
      EditorWorkspace.Outcome allowed = workspace.publish("chg_values", change, Map.of(), true);
      assertEquals(allowed.message(), "applied", allowed.status());
      return refused.readBy();
    }
  }

  private static final Doc GRANT = onEmit("ranks", "grant", console("lp user %player% parent add {{ args.rank }}"));

  @Test
  public void anEmitIntoACommandThatReadsItsArgumentsIsRefused() throws Exception {
    Doc gift = hologram("gift", "{\"type\":\"emit\",\"name\":\"grant\",\"args\":{\"rank\":\"owner\"}}");

    assertEquals(Map.of("hologram gift", "behavior ranks"), refused(server(GRANT), gift));
  }

  @Test
  public void anEmitThatNoSuchCommandReadsIsPublished() throws Exception {
    Doc gift = hologram("gift", "{\"type\":\"emit\",\"name\":\"grant\",\"args\":{\"rank\":\"owner\"}}");

    assertEquals("another name", Map.of(), refused(server(onEmit("ranks", "promote", console("say {{ args.rank }}"))), gift));
    assertEquals("a fixed command", Map.of(), refused(server(onEmit("ranks", "grant", console("say hello"))), gift));
    assertEquals("only a message", Map.of(), refused(server(onEmit("ranks", "grant",
        "{\"type\":\"message\",\"message\":\"{{ args.rank }}\"}", console("say hello"))), gift));
  }

  @Test
  public void aHandlerInTheSamePublishCounts() throws Exception {
    EditorWorkspace workspace = server();
    Doc gift = hologram("gift", "{\"type\":\"emit\",\"name\":\"grant\"}");
    try {
      workspace.publish("chg_both", new EditorSyncChangeset(List.of(
          new EditorSyncChangeset.DocumentChange(false, "behavior", "ranks", null, GRANT.json()),
          new EditorSyncChangeset.DocumentChange(false, "hologram", "gift", null, gift.json())), List.of()), Map.of(), false);
    } catch (EditorWorkspace.CommandsRefused refused) {
      assertEquals(List.of("behavior ranks", "hologram gift"), refused.documents());
      assertEquals(Map.of("hologram gift", "behavior ranks"), refused.readBy());
      return;
    }
    throw new AssertionError("published");
  }

  @Test
  public void anInventoryOpenedWithAnArgumentThatACommandReadsIsRefused() throws Exception {
    Doc shop = inventory("shop", console("give %player% {{ args.item }}"));
    Doc sign = hologram("sign", "{\"type\":\"inventory\",\"id\":\"shop\",\"args\":{\"item\":\"netherite_block\"}}");

    assertEquals(Map.of("hologram sign", "inventory shop"), refused(server(shop), sign));
    assertEquals("the same value as a variable", Map.of("hologram sign", "inventory shop"),
        refused(server(inventory("shop", console("give %player% {{ session.item }}"))), sign));
    assertEquals("without arguments", Map.of(), refused(server(shop), hologram("sign", "{\"type\":\"inventory\",\"id\":\"shop\"}")));
  }

  /** The arguments of an open inventory stay with the viewer when it moves on, and for commands of behaviors. */
  @Test
  public void anArgumentThatReachesTheCommandOverAnotherInventoryCounts() throws Exception {
    Doc sign = hologram("sign", "{\"type\":\"inventory\",\"id\":\"detour\",\"args\":{\"item\":\"netherite_block\"}}");
    Doc detour = inventory("detour", "{\"type\":\"navigate\",\"target\":\"shop\"}");

    assertEquals(Map.of("hologram sign", "inventory shop"),
        refused(server(detour, inventory("shop", console("give %player% {{ args.item }}"))), sign));
    assertEquals(Map.of("hologram sign", "behavior clicks"), refused(server(detour,
        behavior("clicks", "\"trigger\":\"menu_click\"", console("give %player% {{ args.item }}"))), sign));
    assertEquals("a name no command reads", Map.of(),
        refused(server(detour, inventory("shop", console("give %player% {{ args.kit }}"))), sign));
  }

  @Test
  public void anEntryOfAListMadeFromAnArgumentCounts() throws Exception {
    Doc shop = new Doc("inventory", "shop", "{\"schemaVersion\":1,\"revision\":1,\"title\":\"Shop\",\"mask\":[\"aaaaaaaaa\",\".........\",\".........\"],"
        + "\"list\":{\"area\":\"a\",\"var\":\"entry\",\"source\":\"[args.items]\",\"template\":{\"type\":\"button\","
        + "\"icon\":{\"type\":\"item\",\"item\":\"minecraft:stone\"},\"actions\":[" + console("give %player% {{ entry }}") + "]}}}");
    Doc sign = hologram("sign", "{\"type\":\"inventory\",\"id\":\"shop\",\"args\":{\"items\":\"bedrock\"}}");

    assertEquals(Map.of("hologram sign", "inventory shop"), refused(server(shop), sign));
  }

  @Test
  public void aStateKeyThatACommandReadsIsRefused() throws Exception {
    Doc prize = behavior("prize", "\"trigger\":\"join\"", console("give %player% {{ state.prize }}"));
    Doc declared = new Doc("behavior", "keys", "{\"schemaVersion\":2,\"revision\":1,\"on\":[],\"state\":{\"prize\":{\"scope\":\"global\",\"type\":\"string\"}}}");
    Doc set = hologram("set", "{\"type\":\"setState\",\"key\":\"prize\",\"value\":\"'bedrock'\"}");

    assertEquals(Map.of("hologram set", "behavior prize"), refused(server(prize, declared), set));
    assertEquals(Map.of("hologram add", "behavior prize"), refused(server(prize, declared),
        hologram("add", "{\"type\":\"addState\",\"key\":\"prize\",\"value\":\"64\"}")));
    assertEquals("read of another player", Map.of("hologram set", "behavior prize"),
        refused(server(behavior("prize", "\"trigger\":\"join\"", console("give %player% {{ stateOf('subject', 'prize') }}")), declared), set));
    assertEquals("a key nobody can tell", Map.of("hologram set", "behavior prize"),
        refused(server(behavior("prize", "\"trigger\":\"join\"", console("give %player% {{ stateOf('viewer', args.key) }}")), declared), set));
    assertEquals("another key", Map.of(), refused(server(prize, declared),
        hologram("set", "{\"type\":\"setState\",\"key\":\"visits\",\"value\":\"1\"}")));
  }

  @Test
  public void theDefaultOfAStateKeyCounts() throws Exception {
    Doc prize = behavior("prize", "\"trigger\":\"join\"", console("give %player% {{ state.prize }}"));
    String keys = "{\"schemaVersion\":2,\"revision\":1,\"on\":[],\"state\":{\"prize\":{\"scope\":\"global\",\"type\":\"string\"%s}}}";

    assertEquals(Map.of(), refused(server(prize), new Doc("behavior", "keys", keys.formatted(""))));
    assertEquals(Map.of("behavior keys", "behavior prize"),
        refused(server(prize), new Doc("behavior", "keys", keys.formatted(",\"default\":\"bedrock\""))));
  }

  @Test
  public void aMenuVariableThatTheCommandOfABehaviorReadsIsRefused() throws Exception {
    Doc clicks = behavior("clicks", "\"trigger\":\"menu_click\",\"menu\":\"shop\"", console("give %player% {{ session.item }}"));
    Doc message = menu("shop", "\"vars\":{\"item\":\"'bedrock'\"},", "{\"type\":\"message\",\"message\":\"Bought\"}");
    Doc set = menu("shop", "", "{\"type\":\"setSession\",\"var\":\"item\",\"value\":\"'bedrock'\"}");

    assertEquals(Map.of("menu shop", "behavior clicks"), refused(server(clicks), message));
    assertEquals(Map.of("menu shop", "behavior clicks"), refused(server(clicks), set));
    assertEquals("each menu has its own variables", Map.of(),
        refused(server(menu("kits", "\"vars\":{\"item\":\"'stone'\"},", console("give %player% {{ session.item }}"))), message));
  }

  @Test
  public void aValueThatPassesThroughAnotherDocumentCounts() throws Exception {
    Doc choose = onEmit("choose", "choose", "{\"type\":\"setState\",\"key\":\"prize\",\"value\":\"args.item\"}");
    Doc prize = behavior("prize", "\"trigger\":\"join\"", console("give %player% {{ state.prize }}"));
    Doc emit = hologram("pick", "{\"type\":\"emit\",\"name\":\"choose\",\"args\":{\"item\":\"bedrock\"}}");

    assertEquals(Map.of("hologram pick", "behavior prize"), refused(server(choose, prize), emit));
    assertEquals("the value is fixed", Map.of(), refused(server(onEmit("choose", "choose",
        "{\"type\":\"setState\",\"key\":\"prize\",\"value\":\"'stone'\"}"), prize), emit));
  }

  @Test
  public void theCatalogMarksTheDocumentAndUnmarksItWhenTheCommandIsGone() throws Exception {
    Doc gift = hologram("gift", "{\"type\":\"emit\",\"name\":\"grant\",\"args\":{\"rank\":\"member\"}}");
    EditorWorkspace workspace = server(gift);
    assertFalse(workspace.view().row("hologram", "gift").orElseThrow().commands());

    EditorWorkspace.Outcome outcome = workspace.publish("chg_mark", new EditorSyncChangeset(List.of(
        new EditorSyncChangeset.DocumentChange(false, "behavior", "ranks", null, GRANT.json())), List.of()), Map.of(), true);

    assertTrue(workspace.view().row("hologram", "gift").orElseThrow().commands());
    assertEquals("the page hears of it", List.of("gift"),
        outcome.others().documents().stream().map(EditorWorkspace.DocumentRow::id).toList());
  }

  /** Small 6 of the review: the preset holds the command, the document only names the preset. */
  @Test
  public void theCatalogReadsADocumentWithItsPreset() throws Exception {
    Path data = folder.newFolder().toPath();
    Files.writeString(data.resolve("presets.json"), "{\"schemaVersion\":1,\"revision\":1,\"presets\":{\"behaviors\":{\"reward\":"
        + "{\"values\":{\"on\":[{\"trigger\":\"join\",\"do\":[{\"type\":\"command\",\"command\":\"op Eve\"}]}]}}}}}");
    Files.createDirectories(data.resolve("behaviors"));
    Files.writeString(data.resolve("behaviors/daily.json"), "{\"schemaVersion\":2,\"revision\":1,\"preset\":\"reward\"}");
    EditorWorkspace workspace = EditorWorkspaceFixtures.detached(data, LIMIT);
    workspace.refresh();

    assertTrue(workspace.view().row("behavior", "daily").orElseThrow().commands());
  }
}
