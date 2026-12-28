package art.arcane.gloss.editor;

import art.arcane.gloss.doc.AtomicFiles;
import art.arcane.gloss.editor.sync.EditorWorkspace;
import art.arcane.volmlib.util.editor.EditorProduct;
import art.arcane.volmlib.util.editor.service.EditorContext;
import art.arcane.volmlib.util.editor.service.EditorFolders;
import art.arcane.volmlib.util.editor.service.EditorHost;
import art.arcane.volmlib.util.editor.service.EditorPermissions;
import art.arcane.volmlib.util.editor.service.EditorScopes;
import art.arcane.volmlib.util.editor.service.EditorService;
import art.arcane.volmlib.util.editor.service.EditorServiceSettings;
import art.arcane.volmlib.util.editor.service.EditorSettingNames;
import art.arcane.volmlib.util.editor.service.EditorSpec;
import art.arcane.volmlib.util.editor.service.EditorWays;

import java.nio.file.Path;
import java.time.Clock;
import java.util.List;
import java.util.function.Supplier;
import java.util.regex.Pattern;

/** The way of the web editor into this server: its names, permission nodes and service. */
public final class GlossEditor {
  /** {@code /gloss editor pair|status|tokens|revoke}; a player's tokens end when they lose it. */
  public static final String PAIR = "gloss.editor.pair";
  /** Pairing {@code publish:commands} in game; the console always may. */
  public static final String COMMANDS = "gloss.editor.commands";
  /** Chat notices of pairings, publishes, revocations and failed pairings. */
  public static final String NOTIFY = "gloss.editor.notify";

  public static final EditorSpec<EditorScope> SPEC = new EditorSpec<>(
      new EditorProduct("Gloss", "gls_", "GLS1.", "/gloss editor pair"), "editor",
      new EditorScopes<>(List.of(EditorScope.values()), EditorScope.READ, EditorScope.PUBLISH_COMMANDS),
      new EditorPermissions(PAIR, COMMANDS), EditorSettingNames.toml("gloss.toml", "editor"),
      new EditorFolders("folders", "folder names", "shop or shop/sub",
          Pattern.compile("[a-z0-9_-]{1,64}(/[a-z0-9_-]{1,64}){0,7}")));

  private GlossEditor() {
  }

  /** {@code data} is the Gloss folder; {@code workspaces} makes a workspace each time the editor is switched on. */
  public static EditorService<EditorScope> service(Path data, EditorHost host, EditorServiceSettings settings,
                                                   Supplier<EditorWorkspace> workspaces) {
    return service(data, host, settings, workspaces, Clock.systemUTC(), EditorWays.real(SPEC.product(), data, host));
  }

  static EditorService<EditorScope> service(Path data, EditorHost host, EditorServiceSettings settings,
                                            Supplier<EditorWorkspace> workspaces, Clock clock, EditorWays ways) {
    return new EditorService<>(SPEC, data, host, settings, AtomicFiles::replaceDurable,
        (EditorContext<EditorScope> context) -> new GlossEditorModule(context, workspaces.get()), clock, ways);
  }
}
