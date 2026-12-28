package art.arcane.gloss.command;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.editor.EditorScope;
import art.arcane.gloss.editor.GlossEditor;
import art.arcane.gloss.locale.GlossLocalization;
import art.arcane.gloss.locale.GlossMessages;
import art.arcane.volmlib.util.collection.KList;
import art.arcane.volmlib.util.director.DirectorParameterHandler;
import art.arcane.volmlib.util.director.annotations.Director;
import art.arcane.volmlib.util.director.annotations.Param;
import art.arcane.volmlib.util.director.exceptions.DirectorParsingException;
import art.arcane.volmlib.util.director.help.DirectorMiniMenu;
import art.arcane.volmlib.util.editor.EditorTokens;
import art.arcane.volmlib.util.editor.service.EditorContext;
import art.arcane.volmlib.util.editor.service.EditorGrants;
import art.arcane.volmlib.util.editor.service.EditorScopes;
import art.arcane.volmlib.util.editor.service.EditorService;
import art.arcane.volmlib.util.localization.MessageArgs;
import art.arcane.volmlib.util.localization.TextKey;
import org.bukkit.command.CommandSender;
import org.bukkit.command.ConsoleCommandSender;
import org.bukkit.entity.Player;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

/**
 * {@code /gloss editor pair|status|tokens|revoke}: pairing links for the web editor, the same commands and keyed
 * options as {@code /animus editor}.
 */
@Director(name = "editor", description = "Pair the web editor with this server", descriptionKey = "command.help.editor")
public final class CommandGlossEditor {
  private static final String TOKENS_COMMAND = "/gloss editor tokens";
  private static final EditorGrants<EditorScope> GRANTS = new EditorGrants<>(GlossEditor.SPEC);

  private final Gloss plugin;

  public CommandGlossEditor(Gloss plugin) {
    this.plugin = plugin;
  }

  @Director(name = "pair", description = "Make a one-time link that pairs a browser",
      descriptionKey = "command.help.editor.pair")
  public void pair(
      @Param(name = "label", defaultValue = "", description = "Name shown in the token list",
          descriptionKey = "command.help.arg.editor_label") String label,
      @Param(name = "scopes", defaultValue = "", description = "What the editor may do, comma separated",
          descriptionKey = "command.help.arg.editor_scopes", customHandler = ScopesHandler.class) String scopes,
      @Param(name = "folders", defaultValue = "", description = "Limit to these folders, comma separated",
          descriptionKey = "command.help.arg.editor_folders") String folders,
      @Param(name = "expires", defaultValue = "", description = "Lifetime without use, such as 7d, 12h or 30m",
          descriptionKey = "command.help.arg.editor_expires") String expires,
      @Param(name = "sender", contextual = true) CommandSender sender) {
    EditorService<EditorScope> editor = running(sender);
    if (editor == null) {
      return;
    }
    Optional<Player> player = sender instanceof Player online ? Optional.of(online) : Optional.empty();
    EditorTokens.Grant<EditorScope> grant;
    EditorService.Link<EditorScope> link;
    try {
      grant = GRANTS.grant(player.map(Player::getUniqueId), player.isEmpty() || sender.hasPermission(GlossEditor.COMMANDS),
          GlossEditor.COMMANDS, new EditorGrants.Options(label, scopes, folders, expires), editor.settings().tokenDays());
      link = editor.pair(grant, player.map(CommandGlossEditor::nearby).orElse(false));
    } catch (IllegalArgumentException | IOException refused) {
      send(sender, GlossMessages.EDITOR_FAILED, MessageArgs.builder().untrusted("reason", refused.getMessage()).build());
      return;
    }
    long minutes = EditorTokens.PAIRING_LIFETIME.toMinutes();
    String token = link.pairing().tokenId();
    if (player.isEmpty()) {
      send(sender, GlossMessages.EDITOR_LINK_CONSOLE, MessageArgs.builder().untrusted("minutes", minutes)
          .untrusted("url", link.url()).build());
      send(sender, GlossMessages.EDITOR_LINK_DETAILS, MessageArgs.builder()
          .untrusted("scopes", String.join(", ", EditorScopes.wireNames(grant.scopes())))
          .untrusted("folders", grant.folders().isEmpty() ? text(GlossMessages.EDITOR_ALL_FOLDERS, MessageArgs.empty())
              : text(GlossMessages.EDITOR_SOME_FOLDERS, MessageArgs.builder()
                  .untrusted("folders", String.join(", ", grant.folders())).build()))
          .untrusted("lifetime", EditorGrants.describe(grant.lifetime()))
          .untrusted("token", token).build());
      return;
    }
    DirectorMiniMenu.Theme theme = GlossCommandService.menuTheme();
    String ready = text(GlossMessages.EDITOR_LINK_READY, MessageArgs.builder().untrusted("minutes", minutes).build());
    String line = "<dark_gray>[<light_purple>Gloss</light_purple>]:</dark_gray> <green>" + DirectorMiniMenu.escapeText(ready)
        + "</green> " + button("open_url", link.url(), text(GlossMessages.EDITOR_OPEN_HOVER, MessageArgs.empty()),
        "<gradient:" + theme.primaryLeft() + ":" + theme.primaryRight() + ">[" + escape(GlossMessages.EDITOR_OPEN_LABEL)
            + "]</gradient>")
        + " " + button("copy_to_clipboard", link.url(), text(GlossMessages.EDITOR_COPY_HOVER, MessageArgs.empty()),
        "<" + theme.muted() + ">[" + escape(GlossMessages.EDITOR_COPY_LABEL) + "]</" + theme.muted() + ">")
        + " " + button("suggest_command", "/gloss editor revoke " + token,
        text(GlossMessages.EDITOR_REVOKE_HOVER, MessageArgs.empty()),
        "<red>[" + escape(GlossMessages.EDITOR_REVOKE_LABEL) + "]</red>");
    DirectorMiniMenu.deliver(sender, List.of(line));
  }

  @Director(name = "status", description = "Show the editor listener, relay and fingerprint",
      descriptionKey = "command.help.editor.status")
  public void status(@Param(name = "sender", contextual = true) CommandSender sender) {
    EditorService<EditorScope> editor = running(sender);
    if (editor == null) {
      return;
    }
    if (!(sender instanceof Player)) {
      for (String line : editor.status()) {
        send(sender, GlossMessages.EDITOR_LINE, MessageArgs.builder().untrusted("line", line).build());
      }
      return;
    }
    String details = String.join("\n", editor.status());
    String line = "<dark_gray>[<light_purple>Gloss</light_purple>]:</dark_gray> <gray>"
        + DirectorMiniMenu.escapeText(editor.headline()) + "</gray> <hover:show_text:'" + hover(details) + "'><"
        + GlossCommandService.menuTheme().muted() + ">[" + escape(GlossMessages.EDITOR_DETAILS_LABEL) + "]</"
        + GlossCommandService.menuTheme().muted() + "></hover>";
    DirectorMiniMenu.deliver(sender, List.of(line));
  }

  @Director(name = "tokens", description = "List paired browsers", descriptionKey = "command.help.editor.tokens")
  public void tokens(
      @Param(name = "page", defaultValue = "1", description = "One-based list page",
          descriptionKey = "command.help.arg.list_page") int page,
      @Param(name = "sender", contextual = true) CommandSender sender) {
    EditorService<EditorScope> editor = running(sender);
    Optional<EditorContext<EditorScope>> context = editor == null ? Optional.empty() : editor.context();
    if (context.isEmpty()) {
      return;
    }
    List<EditorTokens.Token<EditorScope>> tokens = context.get().tokens().list();
    if (tokens.isEmpty()) {
      send(sender, GlossMessages.EDITOR_TOKENS_EMPTY, MessageArgs.empty());
      return;
    }
    DirectorMiniMenu.Theme theme = GlossCommandService.menuTheme();
    List<String> entries = new ArrayList<>();
    for (EditorTokens.Token<EditorScope> token : tokens) {
      entries.add(GlossCommandPager.entry(token.id(), GRANTS.describe(token, context.get().streams().open(token.id())), theme));
    }
    DirectorMiniMenu.deliver(sender, GlossCommandPager.menu(TOKENS_COMMAND + " · " + tokens.size(), entries, page,
        TOKENS_COMMAND, theme));
  }

  @Director(name = "revoke", description = "End a pairing or cancel a link", descriptionKey = "command.help.editor.revoke")
  public void revoke(
      @Param(name = "token", description = "Token id, or all", descriptionKey = "command.help.arg.editor_token",
          customHandler = TokenHandler.class) String token,
      @Param(name = "sender", contextual = true) CommandSender sender) {
    EditorService<EditorScope> editor = running(sender);
    if (editor == null) {
      return;
    }
    List<String> revoked;
    try {
      revoked = editor.revoke(token);
    } catch (IOException failure) {
      send(sender, GlossMessages.EDITOR_FAILED, MessageArgs.builder().untrusted("reason", failure.getMessage()).build());
      return;
    }
    if (revoked.isEmpty()) {
      send(sender, GlossMessages.EDITOR_UNKNOWN_TOKEN, MessageArgs.builder().untrusted("token", token).build());
    } else if (revoked.size() == 1) {
      send(sender, GlossMessages.EDITOR_REVOKED_ONE, MessageArgs.empty());
    } else {
      send(sender, GlossMessages.EDITOR_REVOKED_MANY, MessageArgs.builder().untrusted("count", revoked.size()).build());
    }
  }

  /** The player sits at this computer, so a link may name its loopback address. */
  private static boolean nearby(Player player) {
    InetSocketAddress address = player.getAddress();
    return address != null && address.getAddress() != null && address.getAddress().isLoopbackAddress();
  }

  private EditorService<EditorScope> running(CommandSender sender) {
    if (!sender.hasPermission(GlossEditor.PAIR)) {
      send(sender, GlossMessages.PERMISSION_DENIED, MessageArgs.builder().untrusted("permission", GlossEditor.PAIR)
          .build());
      return null;
    }
    // Command blocks, RCON and functions pass every permission check.
    if (!(sender instanceof Player || sender instanceof ConsoleCommandSender)) {
      send(sender, GlossMessages.EDITOR_CONSOLE_OR_PLAYER, MessageArgs.empty());
      return null;
    }
    EditorService<EditorScope> editor = plugin.runtime().getEditorService();
    if (editor == null || editor.context().isEmpty()) {
      send(sender, GlossMessages.EDITOR_NOT_RUNNING, MessageArgs.empty());
      return null;
    }
    return editor;
  }

  private static String button(String action, String value, String hover, String label) {
    return "<hover:show_text:'" + hover(hover) + "'><click:" + action + ":'" + value.replace("'", "\\'") + "'>" + label
        + "</click></hover>";
  }

  private static String hover(String text) {
    return DirectorMiniMenu.escapeText(text).replace("\\", "\\\\").replace("'", "\\'");
  }

  private String escape(TextKey key) {
    return DirectorMiniMenu.escapeText(text(key, MessageArgs.empty()));
  }

  private String text(TextKey key, MessageArgs arguments) {
    return plugin.runtime().getLocalization().text(key, arguments);
  }

  private void send(CommandSender sender, TextKey key, MessageArgs arguments) {
    plugin.runtime().getLocalization().send(sender, key, arguments);
  }

  /** Completes {@code scopes=} with every scope name. */
  public static final class ScopesHandler implements DirectorParameterHandler<String> {
    @Override
    public KList<String> getPossibilities() {
      KList<String> names = new KList<>();
      names.addAll(GlossEditor.SPEC.scopes().names());
      return names;
    }

    @Override
    public String toString(String value) {
      return value == null ? "" : value;
    }

    @Override
    public String parse(String in, boolean force) {
      return in == null ? "" : in.strip();
    }

    @Override
    public boolean supports(Class<?> type) {
      return type == String.class;
    }
  }

  /** Completes {@code revoke} with {@code all} and the ids of tokens and open links. */
  public static final class TokenHandler implements DirectorParameterHandler<String> {
    @Override
    public KList<String> getPossibilities() {
      KList<String> options = new KList<>();
      options.add("all");
      Gloss plugin = Gloss.instance;
      EditorService<EditorScope> editor = plugin == null ? null : plugin.runtime().getEditorService();
      if (editor != null) {
        editor.context().ifPresent((EditorContext<EditorScope> context) -> {
          context.tokens().list().forEach((EditorTokens.Token<EditorScope> token) -> options.add(token.id()));
          context.tokens().openPairings().forEach((EditorTokens.Open<EditorScope> open) -> options.add(open.tokenId()));
        });
      }
      return options;
    }

    @Override
    public String toString(String value) {
      return value == null ? "" : value;
    }

    @Override
    public String parse(String in, boolean force) throws DirectorParsingException {
      if (in == null || in.isBlank()) {
        throw new DirectorParsingException(GlossLocalization.globalText(GlossMessages.ERROR_EDITOR_TOKEN_REQUIRED));
      }
      return in.strip();
    }

    @Override
    public boolean supports(Class<?> type) {
      return type == String.class;
    }
  }
}
