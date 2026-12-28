package art.arcane.gloss.editor;

import art.arcane.gloss.doc.WriteNotices;
import art.arcane.gloss.editor.sync.EditorWorkspace;
import art.arcane.gloss.editor.sync.EditorWorkspaceWatch;
import art.arcane.volmlib.util.editor.EditorTokens;
import art.arcane.volmlib.util.editor.service.EditorContext;
import art.arcane.volmlib.util.editor.service.EditorError;
import art.arcane.volmlib.util.editor.service.EditorModule;
import art.arcane.volmlib.util.editor.service.EditorReplies;
import art.arcane.volmlib.util.editor.service.EditorRoute;
import art.arcane.volmlib.util.editor.service.EditorStreams;
import art.arcane.volmlib.util.editor.transport.EditorRequest;
import com.google.gson.JsonObject;

import java.io.IOException;
import java.nio.file.Path;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.concurrent.ArrayBlockingQueue;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.RejectedExecutionException;
import java.util.concurrent.ThreadPoolExecutor;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * What Gloss adds to the editor: the routes over its workspace, and the catalog and publish events.
 *
 * <p>The catalog is read again only when something changed: Gloss's own writes announce themselves, and files
 * changed outside Gloss come from the platform's file events, or where the JDK has none, from comparing file times
 * once a second while a stream is open. Notes are built on their own lane, so neither reads nor the catalog wait
 * for them.
 */
final class GlossEditorModule implements EditorModule<EditorScope> {
  /** How long after Gloss's own last write a refresh waits, so a burst of writes is told once. */
  static final Duration NOTICE_QUIET = Duration.ofMillis(50);
  /** How long a Gloss write marks its file's next change as the server's. */
  static final Duration NOTICED = Duration.ofSeconds(3);

  private final EditorContext<EditorScope> context;
  private final EditorWorkspace workspace;
  private final EditorDocumentRoutes documents;
  private final EditorPublishRoutes publish;
  private final ThreadPoolExecutor notesLane = new ThreadPoolExecutor(1, 1, 0L, TimeUnit.MILLISECONDS,
      new ArrayBlockingQueue<>(4), Thread.ofPlatform().daemon().name("Gloss-editor-notes").factory());
  private final Optional<EditorWorkspaceWatch> watch;
  private final AutoCloseable notices;
  /** Files and folders Gloss wrote lately, with when: a change found there is told as the server's. */
  private final Map<Path, Long> noticed = new ConcurrentHashMap<>();
  private final AtomicBoolean refreshSoon = new AtomicBoolean();
  private final AtomicBoolean refreshQueued = new AtomicBoolean();
  private final AtomicBoolean notesQueued = new AtomicBoolean();

  GlossEditorModule(EditorContext<EditorScope> context, EditorWorkspace workspace) {
    this.context = Objects.requireNonNull(context);
    this.workspace = Objects.requireNonNull(workspace);
    documents = new EditorDocumentRoutes(context, workspace);
    publish = new EditorPublishRoutes(context, workspace);
    watch = watchFiles();
    notices = WriteNotices.listen(this::noticed);
    // The catalog and notes are read once right away, so changes are told against the files as they are now.
    refresh(false);
  }

  @Override
  public Optional<EditorRoute<EditorScope>> route(String method, String[] s) {
    int n = s.length;
    return Optional.ofNullable(switch (method + " " + s[0]) {
      case "GET catalog" -> n == 1 ? read(documents::catalog) : null;
      case "GET documents" -> n == 1 ? read(documents::page)
          : n >= 3 ? read((EditorRequest request, EditorTokens.Token<EditorScope> token) ->
              documents.document(request, token, s)) : null;
      case "GET images" -> n == 2 ? read((EditorRequest request, EditorTokens.Token<EditorScope> token) ->
          documents.image(request, token, s[1])) : null;
      case "GET meta" -> n == 1 ? read(documents::meta) : null;
      case "GET notes" -> n == 1 ? read(documents::notes) : null;
      case "GET history" -> n == 1 ? EditorRoute.of(EditorScope.HISTORY, documents::history) : null;
      case "POST documents" -> n == 2 && s[1].equals("read") ? read(documents::read) : null;
      case "POST images" -> n == 1 ? EditorRoute.of(EditorScope.PUBLISH_IMAGES, publish::upload)
          : n == 2 && s[1].equals("read") ? read(documents::images) : null;
      // Each entry of a publish needs the scope of its own kind.
      case "POST changes" -> n == 1 ? new EditorRoute<>(Optional.empty(), true, publish::publish) : null;
      default -> null;
    });
  }

  private static EditorRoute<EditorScope> read(EditorRoute.Handler<EditorScope> handler) {
    return EditorRoute.of(EditorScope.READ, handler);
  }

  @Override
  public EditorStreams.Feed stream(EditorRequest request, EditorTokens.Token<EditorScope> token, JsonObject open) {
    EditorWorkspace.View view = workspace.view();
    open.addProperty("metaHash", view.metaHash());
    open.addProperty("notesHash", view.notesHash());
    return new EditorFeed(token::reaches);
  }

  @Override
  public void tick() {
    if (watch.isEmpty() && context.streams().open() > 0) {
      refresh(true);
    }
  }

  @Override
  public void ended(String tokenId) {
    publish.ended(tokenId);
  }

  static EditorError folderDenied(EditorTokens.Token<EditorScope> token, String what) {
    JsonObject extra = new JsonObject();
    extra.add("folders", EditorReplies.strings(token.folders()));
    return new EditorError(EditorError.Code.FOLDER_DENIED, "This token cannot reach " + what + "; it is limited to folders "
        + String.join(", ", token.folders()) + ".", -1L, extra);
  }

  /** The platform's file events, or empty where the JDK only polls; then {@link #tick} compares file times. */
  private Optional<EditorWorkspaceWatch> watchFiles() {
    try {
      return EditorWorkspaceWatch.start(context.data(), this::refreshSoon);
    } catch (IOException | RuntimeException failure) {
      context.host().warn("Editor compares file times once a second instead of watching the folder: "
          + failure.getMessage());
      return Optional.empty();
    }
  }

  private void noticed(Path touched) {
    Path path = touched.toAbsolutePath().normalize();
    if (!path.startsWith(context.data()) || path.startsWith(context.data().resolve(GlossEditor.SPEC.state()))) {
      return;
    }
    long at = System.nanoTime();
    noticed.put(path, at);
    if (noticed.size() > 4096) {
      noticed.entrySet().removeIf((Map.Entry<Path, Long> entry) -> at - entry.getValue() > NOTICED.toNanos());
    }
    refreshSoon();
  }

  /** Refreshes {@link #NOTICE_QUIET} after the first of a burst of changes, so the burst is told once. */
  private void refreshSoon() {
    if (refreshSoon.compareAndSet(false, true)) {
      context.later(NOTICE_QUIET, () -> {
        refreshSoon.set(false);
        refresh(false);
      });
    }
  }

  /**
   * Reads the workspace again on the file lane and sends what changed; at most one waits at a time. With
   * {@code ifMoved} it first compares file times and reads nothing when none moved. Each change is told as the
   * server's when Gloss wrote that file (or its folder) lately, else as a file changed outside Gloss. The first read
   * is the baseline the catalog answers from, so it sends nothing.
   */
  private void refresh(boolean ifMoved) {
    if (!refreshQueued.compareAndSet(false, true)) {
      return;
    }
    boolean queued = context.files("Editor could not read the workspace", () -> {
      refreshQueued.set(false);
      boolean first = !workspace.read();
      if (!ifMoved || first || workspace.moved()) {
        EditorWorkspace.Delta delta = workspace.refresh();
        if (!first && delta.contentChanged()) {
          context.streams().publish(EditorCatalogEvents.catalog(delta, this::sourceOf));
        }
      }
      // A publish reads the files itself; its notes are built here too.
      settleNotes();
    });
    if (!queued) {
      refreshQueued.set(false);
    }
  }

  /** {@code server} when Gloss wrote this data-folder path or its folder within {@link #NOTICED}, else {@code file}. */
  private EditorWorkspace.Source sourceOf(String relative) {
    Path file = context.data().resolve(relative).normalize();
    long now = System.nanoTime();
    for (Path candidate : new Path[] {file, file.getParent()}) {
      Long at = candidate == null ? null : noticed.get(candidate);
      if (at != null && now - at < NOTICED.toNanos()) {
        return EditorWorkspace.Source.SERVER;
      }
    }
    return EditorWorkspace.Source.FILE;
  }

  /** Rebuilds the notes on their own lane when documents changed; at most one waits at a time. */
  private void settleNotes() {
    if (!notesQueued.compareAndSet(false, true)) {
      return;
    }
    try {
      notesLane.execute(() -> {
        notesQueued.set(false);
        try {
          String moved = workspace.settleNotes();
          if (moved != null) {
            EditorWorkspace.Delta delta = new EditorWorkspace.Delta(List.of(), List.of(), List.of(), List.of(), null, moved);
            context.streams().publish(EditorCatalogEvents.catalog(delta, EditorWorkspace.Source.SERVER));
          }
        } catch (RuntimeException failure) {
          context.host().warn("Editor could not build its notes: " + failure.getMessage());
        }
      });
    } catch (RejectedExecutionException stopped) {
      notesQueued.set(false);
    }
  }

  @Override
  public void close() {
    try {
      notices.close();
    } catch (Exception impossible) {
      throw new IllegalStateException(impossible);
    }
    watch.ifPresent(EditorWorkspaceWatch::close);
    notesLane.shutdownNow();
  }
}
