package art.arcane.gloss.editor.sync;

import art.arcane.gloss.behavior.BehaviorDoc;
import art.arcane.gloss.config.action.CommandActions;
import art.arcane.gloss.doc.DocumentPresetCatalog;
import art.arcane.volmlib.util.editor.StrictJson;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;

import java.io.IOException;
import java.util.Collection;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.SortedMap;
import java.util.SortedSet;
import java.util.TreeMap;
import java.util.TreeSet;

/** Which documents need {@code publish:commands}. Keeps what it found in a document until its text changes. */
final class EditorCommandDocuments {
  /** What one resolved document holds. */
  private record Known(String source, boolean runs, EditorCommandValues.Values values) {
  }

  /**
   * The documents that need the scope: those that run commands, and those that give a value to the console command
   * of another document, with that document.
   */
  record Needed(SortedSet<String> documents, SortedMap<String, String> readBy) {
    static final Needed NONE = new Needed(Collections.emptySortedSet(), Collections.emptySortedMap());

    boolean contains(String kind, String id) {
      return documents.contains(label(kind, id));
    }
  }

  private Map<String, Known> known = Map.of();

  private static String label(String kind, String id) {
    return kind + " " + id;
  }

  /** Every document of the workspace that needs the scope, read with its preset and the defaults, as the server reads it. */
  Needed needed(Collection<EditorSyncDocuments.Entry> documents) {
    DocumentPresetCatalog presets = DocumentPresetCatalog.empty();
    for (EditorSyncDocuments.Entry document : documents) {
      if (EditorSyncDocumentKind.PRESETS.wireName().equals(document.kind())) {
        presets = DocumentPresetCatalog.parse(DocumentPresetCatalog.FILE_NAME, document.json());
      }
    }
    return needed(documents, presets);
  }

  private Needed needed(Collection<EditorSyncDocuments.Entry> documents, DocumentPresetCatalog presets) {
    Map<String, Known> next = new HashMap<>();
    SortedSet<String> needed = new TreeSet<>();
    SortedMap<String, EditorCommandValues.Values> values = new TreeMap<>();
    for (EditorSyncDocuments.Entry document : documents) {
      String label = label(document.kind(), document.id());
      String source = EditorSyncDocumentKind.parseWireName(document.kind()).resolve(document.json(), presets);
      Known before = known.get(label);
      Known now = before != null && before.source().equals(source) ? before : read(document.kind(), source);
      next.put(label, now);
      values.put(label, now.values());
      if (now.runs()) {
        needed.add(label);
      }
    }
    known = next;
    SortedMap<String, String> readBy = EditorCommandValues.readBy(values);
    needed.addAll(readBy.keySet());
    return new Needed(needed, readBy);
  }

  /** The documents that the publish changes and that need the scope afterwards. A changed preset changes every document that uses it. */
  Needed changed(EditorSyncProject server, EditorSyncPublicationValidator.ValidatedProject validated) {
    DocumentPresetCatalog before = EditorSyncPublicationValidator.presets(server.json());
    DocumentPresetCatalog after = EditorSyncPublicationValidator.presets(validated.project().json());
    Needed all = needed(validated.appliedDocuments().values().stream()
        .map(EditorSyncPublicationValidator.ParsedEntry::entry).toList(), after);
    SortedSet<String> changed = new TreeSet<>();
    for (Map.Entry<EditorSyncPublicationValidator.DocumentKey, EditorSyncPublicationValidator.ParsedEntry> entry
        : validated.appliedDocuments().entrySet()) {
      EditorSyncDocumentKind kind = entry.getKey().kind();
      EditorSyncDocuments.Entry document = entry.getValue().entry();
      EditorSyncPublicationValidator.ParsedEntry old = validated.baseDocuments().get(entry.getKey());
      if (all.contains(document.kind(), document.id()) && (old == null || !old.entry().json().equals(document.json())
          || !kind.resolve(old.entry().json(), before).equals(kind.resolve(document.json(), after)))) {
        changed.add(label(document.kind(), document.id()));
      }
    }
    SortedMap<String, String> readBy = new TreeMap<>(all.readBy());
    readBy.keySet().retainAll(changed);
    return new Needed(changed, readBy);
  }

  /** A body that is no strict JSON, or names a field twice, may read differently on the server, so it counts as running commands. */
  private static Known read(String kind, String source) {
    try {
      JsonObject body = StrictJson.object(source);
      return new Known(source, runsCommands(kind, body), EditorCommandValues.of(kind, body));
    } catch (IOException | RuntimeException unreadable) {
      return new Known(source, true, EditorCommandValues.Values.NONE);
    }
  }

  /**
   * True when publishing this document needs {@code publish:commands}: an action runs a command as the console, or
   * a behavior or a preset for behaviors has any command action, since triggers run it as whoever fires them.
   */
  private static boolean runsCommands(String kind, JsonElement element) {
    if (EditorSyncDocumentKind.BEHAVIOR.wireName().equals(kind)) {
      return CommandActions.any(element, CommandActions::isCommand);
    }
    return CommandActions.any(element, CommandActions::runsAsServer)
        || EditorSyncDocumentKind.PRESETS.wireName().equals(kind) && forBehaviors(element.getAsJsonObject());
  }

  private static boolean forBehaviors(JsonObject presets) {
    for (String section : List.of("defaults", "presets")) {
      if (presets.get(section) instanceof JsonObject kinds
          && CommandActions.any(kinds.get(BehaviorDoc.KIND), CommandActions::isCommand)) {
        return true;
      }
    }
    return false;
  }
}
