package art.arcane.gloss.prompt;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.chat.ChatCapture;
import art.arcane.gloss.expr.ExprVariableNamespaces;
import art.arcane.gloss.locale.GlossMessages;
import art.arcane.gloss.menu.SessionVariables;
import art.arcane.gloss.menu.action.MenuAction;
import art.arcane.gloss.menu.action.ActionContext;
import art.arcane.gloss.service.GlossService;
import art.arcane.gloss.text.TextPipeline;
import art.arcane.gloss.util.common.TextUtils;
import art.arcane.volmlib.util.plugin.ComponentMessenger;
import art.arcane.volmlib.util.plugin.ComponentText;
import org.bukkit.entity.Player;
import org.bukkit.event.EventHandler;
import org.bukkit.event.EventPriority;
import org.bukkit.event.HandlerList;
import org.bukkit.event.Listener;
import org.bukkit.event.player.PlayerQuitEvent;

import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;
import java.util.concurrent.atomic.AtomicBoolean;

/**
 * Routes a request for typed text to whichever editor the author asked for and delivers the answer
 * back into the surface that asked. One prompt per player at a time: two open editors would race
 * for the same session variable and the loser would silently win.
 */
public final class PromptService implements GlossService, Listener {
    public static final String NAME = "prompts";

    private static volatile PromptService active;

    private final Gloss plugin;
    private final SignPrompt sign;
    private final AnvilPrompt anvil;
    private final ChatPrompt chat;
    private final NativeDialogService dialogs;
    private final ConcurrentMap<UUID, PromptRequest> pending = new ConcurrentHashMap<>();

    public PromptService(Gloss plugin) {
        this.plugin = plugin;
        this.sign = new SignPrompt(plugin, this);
        this.anvil = new AnvilPrompt(plugin, this);
        this.chat = new ChatPrompt(this);
        this.dialogs = new NativeDialogService(plugin);
        active = this;
    }

    public static PromptService active() {
        return active;
    }

    @Override
    public String name() {
        return NAME;
    }

    @Override
    public void contribute() {
        ExprVariableNamespaces.global().register(new InputNamespace());
    }

    @Override
    public void enable() {
        active = this;
        sign.enable();
        anvil.enable();
        dialogs.enable();
        if (plugin != null && plugin.getServer() != null) {
            plugin.getServer().getPluginManager().registerEvents(this, plugin);
        }
    }

    @Override
    public void disable() {
        ExprVariableNamespaces.global().unregister(InputNamespace.PREFIX);
        sign.disable();
        anvil.disable();
        dialogs.disable();
        HandlerList.unregisterAll(this);
        pending.clear();
        if (active == this) {
            active = null;
        }
    }

    /** @return true when an editor was opened for the player */
    public boolean prompt(Player viewer, PromptRequest request) {
        if (viewer == null || request == null) {
            return false;
        }
        dialogs.clear(viewer);
        if (pending.putIfAbsent(viewer.getUniqueId(), request) != null) {
            send(viewer, GlossMessages.FORMS_PROMPT_BUSY);
            return false;
        }
        boolean opened = switch (request.kind()) {
            case PromptRequest.ANVIL -> anvil.open(viewer, request);
            case PromptRequest.CHAT -> chat.open(viewer, request);
            default -> sign.open(viewer, request);
        };
        if (!opened) {
            remove(viewer.getUniqueId(), request);
        }
        if (opened && !request.label().isBlank() && !PromptRequest.ANVIL.equals(request.kind())) {
            ComponentMessenger.send(viewer, ComponentText.component(
                TextUtils.parse(TextPipeline.menuText(viewer, request.label()))));
        }
        return opened;
    }

    /** The request this player is answering, or null when they are not answering one. */
    public PromptRequest pending(UUID viewer) {
        return pending.get(viewer);
    }

    public NativeDialogService dialogs() {
        return dialogs;
    }

    public boolean dialog(ActionContext context, DialogDefinition definition) {
        if (!dialogs.available(context.player()) || !context.current()) {
            return false;
        }
        cancel(context.player().getUniqueId());
        return dialogs.open(context, definition);
    }

    /** Delivers a completed answer: the session variable is written, then {@code then} runs. */
    public void complete(Player viewer, PromptRequest request, String value) {
        if (viewer == null || request == null || !remove(viewer.getUniqueId(), request)) {
            return;
        }
        SessionVariables variables = request.origin() == null ? null : request.origin().sessionVariables();
        if (variables != null && !request.variable().isEmpty()) {
            variables.set(request.variable(), value);
        }
        if (request.then().isEmpty()) {
            return;
        }
        InputNamespace.bind(Map.of("value", value),
            () -> MenuAction.execute(request.then(), request.origin()));
    }

    /** Drops a request the player never answered and tells them why nothing happened. */
    public void timeout(Player viewer, PromptRequest request) {
        if (viewer == null || request == null || !remove(viewer.getUniqueId(), request)) {
            return;
        }
        release(viewer.getUniqueId(), request);
        send(viewer, GlossMessages.FORMS_PROMPT_TIMEOUT);
    }

    /** Drops a request without telling anyone: the player is gone or the editor was taken away. */
    public void cancel(UUID viewer) {
        PromptRequest request = pending.remove(viewer);
        if (request != null) {
            release(viewer, request);
        }
    }

    /**
     * A quit is the one end no editor reports. Without this the entry outlives the session and the
     * player comes back permanently refused, because {@code pending} is keyed by UUID.
     */
    @EventHandler(priority = EventPriority.MONITOR)
    public void onQuit(PlayerQuitEvent event) {
        dialogs.cancel(event.getPlayer());
        cancel(event.getPlayer().getUniqueId());
    }

    void cancel(UUID viewer, PromptRequest request) {
        if (remove(viewer, request)) {
            release(viewer, request);
        }
    }

    private boolean remove(UUID viewer, PromptRequest request) {
        AtomicBoolean removed = new AtomicBoolean();
        pending.computeIfPresent(viewer, (id, current) -> {
            if (current != request) {
                return current;
            }
            removed.set(true);
            return null;
        });
        return removed.get();
    }

    /** Lets go of whatever the editor holds outside {@code pending}. */
    private void release(UUID viewer, PromptRequest request) {
        if (PromptRequest.CHAT.equals(request.kind())) {
            ChatCapture.release(viewer);
        } else if (PromptRequest.ANVIL.equals(request.kind())) {
            anvil.release(viewer);
        } else {
            sign.release(viewer, request);
        }
    }

    Gloss plugin() {
        return plugin;
    }

    private void send(Player viewer, art.arcane.volmlib.util.localization.TextKey key) {
        if (plugin != null && plugin.runtime().getLocalization() != null) {
            plugin.runtime().getLocalization().send(viewer, key);
        }
    }
}
