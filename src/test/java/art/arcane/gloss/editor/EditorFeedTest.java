package art.arcane.gloss.editor;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

class EditorFeedTest {
  private static JsonObject catalog(String id, String hash, boolean deleted) {
    JsonObject event = new JsonObject();
    event.addProperty("type", "catalog");
    JsonObject entry = new JsonObject();
    entry.addProperty("kind", "menu");
    entry.addProperty("id", id);
    if (!deleted) {
      entry.addProperty("hash", hash);
    }
    JsonArray list = new JsonArray();
    list.add(entry);
    event.add(deleted ? "deleted" : "documents", list);
    return event;
  }

  @Test
  void queuedChangesMergePerDocumentAndRespectFolders() {
    EditorFeed all = new EditorFeed((String folder) -> true);
    EditorFeed shop = new EditorFeed((String folder) -> folder.equals("shop"));

    for (EditorFeed feed : List.of(all, shop)) {
      assertNull(feed.take(catalog("shop/main", "sha256:1", false)));
      feed.take(catalog("shop/main", "sha256:2", false));
      feed.take(catalog("lobby/main", "sha256:3", false));
      feed.take(catalog("lobby/main", null, true));
    }

    JsonObject frame = all.next();
    JsonObject limited = shop.next();
    assertNull(all.next());
    assertEquals(1, frame.getAsJsonArray("documents").size());
    assertEquals("sha256:2", frame.getAsJsonArray("documents").get(0).getAsJsonObject().get("hash").getAsString());
    assertEquals("lobby/main", frame.getAsJsonArray("deleted").get(0).getAsJsonObject().get("id").getAsString());
    assertEquals(1, limited.getAsJsonArray("documents").size());
    assertFalse(limited.has("deleted"));
  }

  @Test
  void aPublishResultShowsEachStreamOnlyWhatItsFoldersReach() {
    EditorFeed all = new EditorFeed((String folder) -> true);
    EditorFeed shop = new EditorFeed((String folder) -> folder.equals("shop"));
    JsonObject result = new JsonObject();
    result.addProperty("status", "applied");
    result.addProperty("message", "Published 2 changes; 1 kept the server copy: Vault.");
    result.add("documents", entries("id", "shop/a", "secret/b"));
    result.add("deleted", entries("id", "secret/c"));
    result.add("images", entries("path", "shop/x.png", "secret/y.png"));
    result.add("removedImages", entries("path", "secret/z.png"));
    JsonArray conflicts = entries("id", "secret/d");
    conflicts.get(0).getAsJsonObject().addProperty("name", "Vault");
    result.add("conflicts", conflicts);
    JsonObject change = new JsonObject();
    change.addProperty("type", "change");
    change.add("result", result);

    JsonObject seen = shop.take(change).getAsJsonObject("result");
    JsonObject whole = all.take(change).getAsJsonObject("result");

    assertEquals(1, seen.getAsJsonArray("documents").size());
    assertEquals(1, seen.getAsJsonArray("images").size());
    assertTrue(seen.getAsJsonArray("deleted").isEmpty());
    assertTrue(seen.getAsJsonArray("removedImages").isEmpty());
    assertTrue(seen.getAsJsonArray("conflicts").isEmpty());
    assertFalse(seen.toString().contains("secret"), seen.toString());
    assertFalse(seen.toString().contains("Vault"), seen.toString());
    assertEquals(2, whole.getAsJsonArray("documents").size());
    assertEquals(result.get("message"), whole.get("message"));
  }

  private static JsonArray entries(String field, String... values) {
    JsonArray entries = new JsonArray();
    for (String value : values) {
      JsonObject entry = new JsonObject();
      entry.addProperty("kind", field.equals("id") ? "menu" : "image");
      entry.addProperty(field, value);
      entries.add(entry);
    }
    return entries;
  }

  @Test
  void aBigBurstIsSentInFramesOfBoundedSize() {
    EditorFeed feed = new EditorFeed((String folder) -> true);
    JsonObject burst = new JsonObject();
    burst.addProperty("type", "catalog");
    JsonArray documents = new JsonArray();
    for (int index = 0; index < 1575; index++) {
      JsonObject entry = new JsonObject();
      entry.addProperty("kind", "hologram");
      entry.addProperty("id", "seed-" + index);
      entry.addProperty("hash", "sha256:" + "a".repeat(64));
      entry.addProperty("path", "holograms/seed-" + index + ".json");
      documents.add(entry);
    }
    burst.add("documents", documents);
    feed.take(burst);

    int entries = 0;
    int frames = 0;
    for (JsonObject frame = feed.next(); frame != null; frame = feed.next()) {
      assertTrue(frame.toString().length() < EditorFeed.CATALOG_FRAME_BYTES + 512);
      entries += frame.getAsJsonArray("documents").size();
      frames++;
    }
    assertEquals(1575, entries);
    assertTrue(frames <= 11);
  }
}
