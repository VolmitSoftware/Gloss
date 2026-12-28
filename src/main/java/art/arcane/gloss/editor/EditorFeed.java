package art.arcane.gloss.editor;

import art.arcane.volmlib.util.editor.service.EditorStreams;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.nio.charset.StandardCharsets;
import java.util.Iterator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.function.Predicate;

/**
 * What one event stream gets: catalog changes, merged per document and image and sent in frames of at most
 * {@link #CATALOG_FRAME_BYTES} of entries, and publish results. Both hold only what the token's folders reach.
 */
final class EditorFeed implements EditorStreams.Feed {
  /** The most entry bytes one catalog frame carries, so a frame fits the smallest relay frame limit. */
  static final int CATALOG_FRAME_BYTES = 48 * 1024;

  private final Predicate<String> reaches;
  /** Catalog changes waiting to be sent, by key: a newer version or a removal replaces the older one. */
  private final Map<String, JsonObject> documents = new LinkedHashMap<>();
  private final Map<String, JsonObject> deleted = new LinkedHashMap<>();
  private final Map<String, JsonObject> images = new LinkedHashMap<>();
  private final Map<String, JsonObject> removedImages = new LinkedHashMap<>();
  private final Map<String, String> sections = new LinkedHashMap<>();

  /** {@code reaches} answers for a folder. */
  EditorFeed(Predicate<String> reaches) {
    this.reaches = Objects.requireNonNull(reaches);
  }

  /** The folder of a document id or image path: everything before its last slash. */
  static String folder(String idOrPath) {
    int slash = idOrPath.lastIndexOf('/');
    return slash < 0 ? "" : idOrPath.substring(0, slash);
  }

  @Override
  public JsonObject take(JsonObject event) {
    return switch (event.get("type").getAsString()) {
      case "catalog" -> {
        merge(event);
        yield null;
      }
      case "change" -> visibleChange(event);
      default -> event.deepCopy();
    };
  }

  /**
   * The change event with only the entries and conflicts in folders the stream reaches, or null when none of its
   * entries is. When anything was left out, the message goes too, since it can name what was left out.
   */
  private JsonObject visibleChange(JsonObject event) {
    JsonObject change = event.deepCopy();
    JsonObject result = change.getAsJsonObject("result");
    boolean hidden = false;
    boolean shown = false;
    for (String field : List.of("documents", "deleted", "images", "removedImages", "conflicts")) {
      if (!result.has(field)) {
        continue;
      }
      JsonArray kept = new JsonArray();
      for (JsonElement element : result.getAsJsonArray(field)) {
        JsonObject entry = element.getAsJsonObject();
        String key = entry.has("path") ? entry.get("path").getAsString() : entry.get("id").getAsString();
        if (reaches.test(folder(key))) {
          kept.add(entry);
        } else {
          hidden = true;
        }
      }
      result.add(field, kept);
      shown |= !field.equals("conflicts") && !kept.isEmpty();
    }
    if (!shown) {
      return null;
    }
    if (hidden) {
      result.remove("message");
    }
    return change;
  }

  /** Later versions replace earlier ones; a removal replaces a waiting version and the other way round. */
  private void merge(JsonObject event) {
    mergeInto(event, "documents", "id", documents, deleted, true);
    mergeInto(event, "deleted", "id", deleted, documents, true);
    mergeInto(event, "images", "path", images, removedImages, false);
    mergeInto(event, "removedImages", "path", removedImages, images, false);
    for (String section : List.of("metaHash", "notesHash")) {
      if (event.has(section)) {
        sections.put(section, event.get(section).getAsString());
      }
    }
  }

  private void mergeInto(JsonObject event, String field, String keyField, Map<String, JsonObject> into,
                         Map<String, JsonObject> opposite, boolean document) {
    if (!event.has(field)) {
      return;
    }
    for (JsonElement element : event.getAsJsonArray(field)) {
      JsonObject entry = element.getAsJsonObject();
      String keyValue = entry.get(keyField).getAsString();
      if (!reaches.test(folder(keyValue))) {
        continue;
      }
      String key = document ? entry.get("kind").getAsString() + "\n" + keyValue : keyValue;
      opposite.remove(key);
      into.remove(key);
      into.put(key, entry.deepCopy());
    }
  }

  /** The oldest waiting catalog changes up to {@link #CATALOG_FRAME_BYTES}; at least one entry. Null when none wait. */
  @Override
  public JsonObject next() {
    if (documents.isEmpty() && deleted.isEmpty() && images.isEmpty() && removedImages.isEmpty() && sections.isEmpty()) {
      return null;
    }
    JsonObject frame = new JsonObject();
    frame.addProperty("type", "catalog");
    int[] bytes = {0};
    boolean full = drain(documents, frame, "documents", bytes)
        || drain(deleted, frame, "deleted", bytes)
        || drain(images, frame, "images", bytes)
        || drain(removedImages, frame, "removedImages", bytes);
    if (!full) {
      sections.forEach(frame::addProperty);
      sections.clear();
    }
    return frame;
  }

  /** Moves waiting entries into the frame; true when the frame filled before they ran out. */
  private static boolean drain(Map<String, JsonObject> waiting, JsonObject frame, String field, int[] bytes) {
    if (waiting.isEmpty()) {
      return false;
    }
    JsonArray into = new JsonArray();
    boolean full = false;
    for (Iterator<JsonObject> iterator = waiting.values().iterator(); iterator.hasNext(); ) {
      JsonObject entry = iterator.next();
      int size = entry.toString().getBytes(StandardCharsets.UTF_8).length;
      if (bytes[0] > 0 && bytes[0] + size > CATALOG_FRAME_BYTES) {
        full = true;
        break;
      }
      bytes[0] += size;
      into.add(entry);
      iterator.remove();
    }
    if (!into.isEmpty()) {
      frame.add(field, into);
    }
    return full;
  }
}
