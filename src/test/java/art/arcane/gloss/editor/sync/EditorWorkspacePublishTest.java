package art.arcane.gloss.editor.sync;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import org.junit.Rule;
import org.junit.Test;
import org.junit.rules.TemporaryFolder;

import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertTrue;

public class EditorWorkspacePublishTest {
  private static final int LIMIT = 64 * 1024 * 1024;

  @Rule
  public TemporaryFolder folder = new TemporaryFolder();

  @Test
  public void aPublishAnswersForItsOwnKeysAndHandsBackWhatElseChanged() throws Exception {
    Path data = folder.newFolder("data").toPath();
    EditorWorkspaceFixtures.hologram(data, "welcome", "Welcome");
    EditorWorkspaceFixtures.hologram(data, "spawn", "Spawn");
    EditorWorkspace workspace = EditorWorkspaceFixtures.detached(data, LIMIT);
    workspace.refresh();
    String welcome = workspace.view().row("hologram", "welcome").orElseThrow().hash();
    Files.writeString(data.resolve("holograms/spawn.json"), EditorWorkspaceFixtures.hologramJson(2L, "In game"));

    EditorWorkspace.Outcome outcome = workspace.publish("chg_own", put("welcome", welcome, "Published"), Map.of(), true);

    assertEquals("applied", outcome.status());
    assertEquals(List.of("welcome"), ids(outcome.delta()));
    assertEquals(List.of("spawn"), ids(outcome.others()));
  }

  @Test
  public void aKeyThatKeptTheServerCopyIsHandedBackAsTheServersChange() throws Exception {
    Path data = folder.newFolder("data").toPath();
    EditorWorkspaceFixtures.hologram(data, "spawn", "Spawn");
    EditorWorkspaceFixtures.hologram(data, "welcome", "Welcome");
    EditorWorkspace workspace = EditorWorkspaceFixtures.detached(data, LIMIT);
    workspace.refresh();
    String spawn = workspace.view().row("hologram", "spawn").orElseThrow().hash();
    String welcome = workspace.view().row("hologram", "welcome").orElseThrow().hash();
    Files.writeString(data.resolve("holograms/spawn.json"), EditorWorkspaceFixtures.hologramJson(2L, "In game"));

    EditorWorkspace.Outcome outcome = workspace.publish("chg_kept", new EditorSyncChangeset(List.of(
        new EditorSyncChangeset.DocumentChange(false, "hologram", "spawn", spawn,
            EditorWorkspaceFixtures.hologramJson(1L, "Mine")),
        new EditorSyncChangeset.DocumentChange(false, "hologram", "welcome", welcome,
            EditorWorkspaceFixtures.hologramJson(1L, "Published"))), List.of()), Map.of(), true);

    assertEquals(1, outcome.conflicts().size());
    assertEquals(List.of("welcome"), ids(outcome.delta()));
    assertEquals(List.of("spawn"), ids(outcome.others()));
  }

  @Test
  public void anUnreadableDocumentElsewhereDoesNotStopAPublish() throws Exception {
    Path data = folder.newFolder("data").toPath();
    EditorWorkspaceFixtures.hologram(data, "welcome", "Welcome");
    Files.writeString(data.resolve("holograms/broken.json"), "{\"schemaVersion\":");
    EditorWorkspace workspace = EditorWorkspaceFixtures.detached(data, LIMIT);
    workspace.refresh();
    String welcome = workspace.view().row("hologram", "welcome").orElseThrow().hash();

    EditorWorkspace.Outcome outcome = workspace.publish("chg_broken", put("welcome", welcome, "Published"), Map.of(), true);

    assertEquals(outcome.message(), "applied", outcome.status());
    assertTrue(Files.readString(data.resolve("holograms/welcome.json")).contains("Published"));
    assertEquals("{\"schemaVersion\":", Files.readString(data.resolve("holograms/broken.json")));
  }

  @Test
  public void aDocumentThatTurnsUnreadableIsNotReportedAsDeleted() throws Exception {
    Path data = folder.newFolder("data").toPath();
    EditorWorkspaceFixtures.hologram(data, "spawn", "Spawn");
    EditorWorkspace workspace = EditorWorkspaceFixtures.detached(data, LIMIT);
    workspace.refresh();
    String before = workspace.view().row("hologram", "spawn").orElseThrow().hash();
    Files.writeString(data.resolve("holograms/spawn.json"), "{\"schemaVersion\":");

    EditorWorkspace.Delta unreadable = workspace.refresh();
    String kept = workspace.view().row("hologram", "spawn").orElseThrow().hash();
    Files.writeString(data.resolve("holograms/spawn.json"), EditorWorkspaceFixtures.hologramJson(2L, "Fixed"));
    EditorWorkspace.Delta readable = workspace.refresh();

    assertTrue(unreadable.deleted().isEmpty());
    assertEquals(before, kept);
    assertEquals(List.of("spawn"), ids(readable));
  }

  @Test
  public void aPublishToAnUnreadableDocumentKeepsTheFileAndNamesItAsAConflict() throws Exception {
    Path data = folder.newFolder("data").toPath();
    EditorWorkspaceFixtures.hologram(data, "spawn", "Spawn");
    EditorWorkspaceFixtures.hologram(data, "welcome", "Welcome");
    EditorWorkspace workspace = EditorWorkspaceFixtures.detached(data, LIMIT);
    workspace.refresh();
    String spawn = workspace.view().row("hologram", "spawn").orElseThrow().hash();
    String welcome = workspace.view().row("hologram", "welcome").orElseThrow().hash();
    Files.writeString(data.resolve("holograms/spawn.json"), "{\"schemaVersion\":");

    EditorWorkspace.Outcome outcome = workspace.publish("chg_mixed", new EditorSyncChangeset(List.of(
        new EditorSyncChangeset.DocumentChange(false, "hologram", "spawn", spawn,
            EditorWorkspaceFixtures.hologramJson(1L, "Mine")),
        new EditorSyncChangeset.DocumentChange(false, "hologram", "welcome", welcome,
            EditorWorkspaceFixtures.hologramJson(1L, "Published"))), List.of()), Map.of(), true);

    assertEquals(outcome.message(), "applied", outcome.status());
    assertEquals(1, outcome.conflicts().size());
    assertEquals("spawn", outcome.conflicts().getFirst().id());
    assertEquals("{\"schemaVersion\":", Files.readString(data.resolve("holograms/spawn.json")));
    assertTrue(Files.readString(data.resolve("holograms/welcome.json")).contains("Published"));
  }

  @Test
  public void deletingACustomizedShippedDefaultResetsItToTheStockCopy() throws Exception {
    Path data = folder.newFolder("data").toPath();
    Path board = data.resolve("boards/default.json");
    Files.createDirectories(board.getParent());
    JsonObject custom = stock("boards/default.json");
    custom.addProperty("revision", 4L);
    custom.getAsJsonObject("presentation").addProperty("title", "&dCustom default");
    Files.writeString(board, custom.toString());
    EditorWorkspace workspace = EditorWorkspaceFixtures.detached(data, LIMIT);
    workspace.refresh();
    String base = workspace.view().row("scoreboard", "default").orElseThrow().hash();

    EditorWorkspace.Outcome outcome = workspace.publish("chg_reset", new EditorSyncChangeset(List.of(
        new EditorSyncChangeset.DocumentChange(true, "scoreboard", "default", base, null)), List.of()), Map.of(), true);

    assertEquals(outcome.message(), "applied", outcome.status());
    assertTrue(outcome.message(), outcome.message().contains("scoreboard default"));
    assertTrue(outcome.delta().deleted().isEmpty());
    assertEquals(List.of("default"), ids(outcome.delta()));
    JsonObject written = JsonParser.parseString(Files.readString(board)).getAsJsonObject();
    assertEquals(5L, written.get("revision").getAsLong());
    written.remove("revision");
    JsonObject expected = stock("boards/default.json");
    expected.remove("revision");
    assertEquals(expected, written);
  }

  private static final String CONSOLE_MENU = "{\"components\":[{\"id\":\"buy\",\"offset\":[0,0,0],\"data\":{\"type\":\"button\","
      + "\"actions\":[{\"type\":\"command\",\"source\":\"server\",\"command\":\"op Eve\"}]}}]}";
  private static final String PLAYER_BEHAVIOR = "{\"on\":[{\"trigger\":\"join\",\"do\":[{\"type\":\"command\",\"command\":\"op Eve\"}]}]}";

  private EditorWorkspace workspace(String presets, String... menus) throws IOException {
    Path data = folder.newFolder().toPath();
    if (!presets.isEmpty()) {
      Files.writeString(data.resolve("presets.json"), presets);
    }
    for (int index = 0; index < menus.length; index += 2) {
      EditorWorkspaceFixtures.menu(data, menus[index], menus[index + 1]);
    }
    EditorWorkspace workspace = EditorWorkspaceFixtures.detached(data, LIMIT);
    workspace.refresh();
    return workspace;
  }

  private static String presets(long revision, String kind, String values) {
    return "{\"schemaVersion\":1,\"revision\":" + revision + ",\"presets\":{\"" + kind + "\":{\"shared\":{\"values\":" + values + "}}}}";
  }

  /** The documents a publisher without publish:commands is refused for. */
  private static List<String> refused(EditorWorkspace workspace, String kind, String id, String json) throws Exception {
    String base = workspace.view().row(kind, id).map(EditorWorkspace.DocumentRow::hash).orElse(null);
    EditorSyncChangeset change = new EditorSyncChangeset(List.of(
        new EditorSyncChangeset.DocumentChange(false, kind, id, base, json)), List.of());
    try {
      EditorWorkspace.Outcome outcome = workspace.publish("chg_commands", change, Map.of(), false);
      assertEquals(outcome.message(), "applied", outcome.status());
      return List.of();
    } catch (EditorWorkspace.CommandsRefused refused) {
      assertEquals(outcomeOf(workspace, kind, id), base);
      EditorWorkspace.Outcome allowed = workspace.publish("chg_commands", change, Map.of(), true);
      assertEquals(allowed.message(), "applied", allowed.status());
      return refused.documents();
    }
  }

  private static String outcomeOf(EditorWorkspace workspace, String kind, String id) {
    workspace.refresh();
    return workspace.view().row(kind, id).map(EditorWorkspace.DocumentRow::hash).orElse(null);
  }

  @Test
  public void commandsNeedTheirPermissionAndTheRestDoesNot() throws Exception {
    assertEquals(List.of("menu admin"), refused(workspace(""), "menu", "admin", CONSOLE_MENU));
    assertEquals(List.of(), refused(workspace(""), "menu", "admin", CONSOLE_MENU.replace("\"source\":\"server\",", "")));
    assertEquals(List.of("behavior join"), refused(workspace(""), "behavior", "join", behavior(PLAYER_BEHAVIOR)));
  }

  @Test
  public void commandsThatComeFromAPresetCount() throws Exception {
    EditorWorkspace menus = workspace(presets(1L, "menus", CONSOLE_MENU));
    assertEquals(List.of("menu admin"), refused(menus, "menu", "admin", "{\"preset\":\"shared\"}"));
    EditorWorkspace behaviors = workspace(presets(1L, "behaviors", PLAYER_BEHAVIOR));
    assertEquals(List.of("behavior join"), refused(behaviors, "behavior", "join", behavior("{\"preset\":\"shared\"}")));
  }

  @Test
  public void aPresetThatBringsCommandsIntoDocumentsCounts() throws Exception {
    EditorWorkspace used = workspace(presets(1L, "menus", "{\"components\":[]}"), "admin", "{\"preset\":\"shared\"}");
    assertEquals(List.of("menu admin", "presets presets"), refused(used, "presets", "presets", presets(1L, "menus", CONSOLE_MENU)));
    EditorWorkspace unused = workspace(presets(1L, "behaviors", "{\"on\":[]}"));
    assertEquals("nobody uses it yet", List.of("presets presets"), refused(unused, "presets", "presets", presets(1L, "behaviors", PLAYER_BEHAVIOR)));
  }

  @Test
  public void aPresetWithoutCommandsNeedsNoMoreForDocumentsThatRunThem() throws Exception {
    EditorWorkspace workspace = workspace(presets(1L, "menus", "{\"components\":[]}"), "admin", CONSOLE_MENU, "shop", "{\"preset\":\"shared\"}");
    assertEquals(List.of(), refused(workspace, "presets", "presets", presets(1L, "menus", "{\"components\":[],\"offset\":[0,1,0]}")));
  }

  @Test
  public void aBodyThatNamesAFieldTwiceCounts() throws Exception {
    String twice = CONSOLE_MENU.substring(0, CONSOLE_MENU.length() - 1) + ",\"components\":[]}";
    assertEquals(List.of("menu admin"), refused(workspace(""), "menu", "admin", twice));
  }

  private static String behavior(String values) {
    return "{\"schemaVersion\":2,\"revision\":1," + values.substring(1);
  }

  private static JsonObject stock(String resource) throws IOException {
    try (InputStream stream = EditorWorkspacePublishTest.class.getResourceAsStream("/defaults/" + resource)) {
      return JsonParser.parseString(new String(stream.readAllBytes(), StandardCharsets.UTF_8)).getAsJsonObject();
    }
  }

  private static EditorSyncChangeset put(String id, String base, String line) {
    return new EditorSyncChangeset(List.of(new EditorSyncChangeset.DocumentChange(false, "hologram", id, base,
        EditorWorkspaceFixtures.hologramJson(1L, line))), List.of());
  }

  private static List<String> ids(EditorWorkspace.Delta delta) {
    List<String> ids = new ArrayList<>();
    for (EditorWorkspace.DocumentRow row : delta.documents()) {
      ids.add(row.id());
    }
    return ids;
  }
}
