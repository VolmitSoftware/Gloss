package art.arcane.gloss.editor;

import art.arcane.gloss.editor.sync.EditorWorkspaceFixtures;
import art.arcane.volmlib.util.editor.EditorTokens;
import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.List;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

class EditorServiceTest {
  @TempDir
  Path data;

  @Test
  void aPairingOfVersion331StaysValid() throws Exception {
    String secret = "A".repeat(43);
    Files.createDirectories(data.resolve("editor"));
    Files.writeString(data.resolve("editor/tokens.json"), """
        {
          "schemaVersion": 1,
          "tokens": [
            {
              "id": "tok_AAAAAAAAAAAAAAAA",
              "hash": "%s",
              "label": "laptop",
              "scopes": ["read", "history", "publish:world"],
              "folders": ["shop"],
              "created": "2026-11-12T10:00:00Z",
              "expires": "2026-11-19T10:00:00Z",
              "lifetimeSeconds": 604800,
              "lastUsed": "2026-11-12T11:00:00Z",
              "counter": 7,
              "client": "Chrome on macOS",
              "adminChecked": "2026-11-12T10:00:00Z"
            }
          ],
          "ended": [
            {"id": "tok_BBBBBBBBBBBBBBBB", "expires": "2026-11-19T10:00:00Z", "expired": false}
          ]
        }
        """.formatted(EditorTokens.sha256("gls_tok_AAAAAAAAAAAAAAAA." + secret)));

    try (EditorTestServer server = new EditorTestServer(data)) {
      JsonObject token = server.get("/v1/token", "gls_tok_AAAAAAAAAAAAAAAA." + secret).body();

      assertEquals("[\"read\",\"history\",\"publish:world\"]", token.getAsJsonArray("scopes").toString());
      assertEquals("[\"shop\"]", token.getAsJsonArray("folders").toString());
      assertEquals("token-revoked", server.get("/v1/token", "gls_tok_BBBBBBBBBBBBBBBB." + secret).code());
      assertEquals(List.of(), server.host.warnings);
    }
  }

  @Test
  void aPublishIsToldInTheConsoleAndInChat() throws Exception {
    EditorWorkspaceFixtures.hologram(data, "welcome", "Welcome");
    try (EditorTestServer server = new EditorTestServer(data)) {
      JsonObject change = new JsonObject();
      change.addProperty("op", "put");
      change.addProperty("kind", "hologram");
      change.addProperty("id", "arrival");
      change.addProperty("json", EditorWorkspaceFixtures.hologramJson(1L, "Hello"));
      JsonArray documents = new JsonArray();
      documents.add(change);
      JsonObject publish = new JsonObject();
      publish.addProperty("idempotencyKey", "pub-0000000000000040");
      publish.add("documents", documents);

      server.post("/v1/changes", server.pair(), publish, true);

      assertTrue(server.host.logs.stream().anyMatch((String line) -> line.matches(
          "Web editor publish by tok_\\S+ \\(laptop\\): Published 1 change\\.")), server.host.logs.toString());
      assertTrue(server.host.notices.contains("Console's editor: Published 1 change."), server.host.notices.toString());
    }
  }

  @Test
  void aDocumentReadIsAnsweredWhileTheNotesAreBuilt() throws Exception {
    EditorWorkspaceFixtures.hologram(data, "welcome", "Welcome");
    EditorWorkspaceFixtures.NotesGate notes = new EditorWorkspaceFixtures.NotesGate();
    try (EditorTestServer server = new EditorTestServer(data, notes)) {
      String token = server.pair();
      server.get("/v1/notes", token);
      EditorTestServer.Events events = server.events(token);
      events.next("open", Duration.ofSeconds(5));
      notes.armed = true;

      EditorWorkspaceFixtures.hologram(data, "welcome", "Changed outside Gloss");
      JsonObject catalog = events.next("catalog", Duration.ofSeconds(5));
      boolean building = notes.entered.await(5, TimeUnit.SECONDS);
      long started = System.nanoTime();
      EditorTestServer.Answer read = server.post("/v1/documents/read", token, refs("hologram", "welcome"), false);
      long millis = (System.nanoTime() - started) / 1_000_000L;
      notes.release.countDown();
      events.close();

      assertNotNull(catalog);
      assertTrue(building);
      assertEquals(200, read.status());
      assertTrue(read.body().toString().contains("Changed outside Gloss"), read.body().toString());
      assertTrue(millis < 500, "the read waited " + millis + " ms");
    }
  }

  @Test
  void aFileChangedOutsideGlossReachesStreamsWhileTheNotesAreBuilt() throws Exception {
    EditorWorkspaceFixtures.hologram(data, "welcome", "Welcome");
    EditorWorkspaceFixtures.hologram(data, "other", "Other");
    EditorWorkspaceFixtures.NotesGate notes = new EditorWorkspaceFixtures.NotesGate();
    try (EditorTestServer server = new EditorTestServer(data, notes)) {
      String token = server.pair();
      server.get("/v1/notes", token);
      EditorTestServer.Events events = server.events(token);
      events.next("open", Duration.ofSeconds(5));
      notes.armed = true;
      EditorWorkspaceFixtures.hologram(data, "welcome", "Changed outside Gloss");
      events.next("catalog", Duration.ofSeconds(5));
      boolean building = notes.entered.await(5, TimeUnit.SECONDS);

      long started = System.nanoTime();
      EditorWorkspaceFixtures.hologram(data, "other", "Changed while the notes build");
      JsonObject catalog = events.next("catalog", Duration.ofSeconds(3));
      long millis = (System.nanoTime() - started) / 1_000_000L;
      notes.release.countDown();
      events.close();

      assertTrue(building);
      assertNotNull(catalog, "no catalog frame while the notes were built");
      assertEquals("other", catalog.getAsJsonArray("documents").get(0).getAsJsonObject().get("id").getAsString());
      assertTrue(millis < 1500, "the change took " + millis + " ms");
    }
  }

  private static JsonObject refs(String kind, String id) {
    JsonObject ref = new JsonObject();
    ref.addProperty("kind", kind);
    ref.addProperty("id", id);
    JsonArray refs = new JsonArray();
    refs.add(ref);
    JsonObject body = new JsonObject();
    body.add("refs", refs);
    return body;
  }

  @Test
  void aDeletedDocumentReachesOpenStreamsAsADeletion() throws Exception {
    EditorWorkspaceFixtures.hologram(data, "welcome", "Welcome");
    EditorWorkspaceFixtures.hologram(data, "gone", "Gone");
    try (EditorTestServer server = new EditorTestServer(data)) {
      EditorTestServer.Events events = server.events(server.pair());
      events.next("open", Duration.ofSeconds(5));

      Files.delete(data.resolve("holograms/gone.json"));
      JsonObject catalog = events.next("catalog", Duration.ofSeconds(4));
      while (catalog != null && !catalog.has("deleted")) {
        catalog = events.next("catalog", Duration.ofSeconds(4));
      }
      events.close();

      assertEquals("gone", catalog.getAsJsonArray("deleted").get(0).getAsJsonObject().get("id").getAsString());
      assertEquals("file", catalog.getAsJsonArray("deleted").get(0).getAsJsonObject().get("source").getAsString());
    }
  }
}
