package art.arcane.gloss.command;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.api.AnchoredHologram;
import art.arcane.gloss.api.IconBillboard;
import art.arcane.gloss.config.action.MenuActionData;
import art.arcane.gloss.hologram.HologramBaselines;
import art.arcane.gloss.hologram.HologramDoc;
import art.arcane.gloss.locale.GlossLocalization;
import art.arcane.gloss.locale.GlossMessages;
import art.arcane.volmlib.util.director.DirectorOrigin;
import art.arcane.volmlib.util.director.annotations.Director;
import art.arcane.volmlib.util.director.annotations.Param;
import art.arcane.volmlib.util.director.help.DirectorMiniMenu;
import art.arcane.volmlib.util.localization.MessageArgs;
import art.arcane.volmlib.util.localization.MessageArgument;
import org.bukkit.Bukkit;
import org.bukkit.Location;
import org.bukkit.command.CommandSender;
import org.bukkit.entity.Player;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

@Director(name = "hologram", aliases = {"holo", "h"}, descriptionKey = "command.help.hologram", description = "Create and manage holograms")
public class CommandGlossHologram {
    private static final String LIST_COMMAND = "/gloss hologram list";

    private final Gloss plugin;

    public CommandGlossHologram(Gloss plugin) {
        this.plugin = plugin;
    }

    @Director(name = "create", sync = true, origin = DirectorOrigin.PLAYER, descriptionKey = "command.help.hologram.create", description = "Create a hologram at your location")
    public void create(@Param(name = "player", contextual = true) Player player,
                       @Param(name = "id", descriptionKey = "command.help.hologram.create.id", description = "Unique hologram id") String id) {
        if (GlossCommandMessages.denied(player, "gloss.holograms.create")) {
            return;
        }
        if (plugin.runtime().holograms().has(id)) {
            GlossCommandMessages.send(player, GlossMessages.HOLOGRAM_EXISTS, MessageArgument.untrusted("id", id));
            return;
        }

        AnchoredHologram hologram = plugin.runtime().holograms().create(id, player.getLocation());
        hologram.setLines(HologramBaselines.defaultLines());
        GlossCommandMessages.send(player, GlossMessages.HOLOGRAM_CREATED, MessageArgument.untrusted("id", id));
    }

    @Director(name = "delete", sync = true, descriptionKey = "command.help.hologram.delete", description = "Delete a hologram")
    public void delete(@Param(name = "sender", contextual = true) CommandSender sender,
                       @Param(name = "id", descriptionKey = "command.help.hologram.delete.id", description = "Hologram id to delete") String id) {
        if (GlossCommandMessages.denied(sender, "gloss.holograms.delete")) {
            return;
        }
        if (!plugin.runtime().holograms().has(id)) {
            GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_MISSING, MessageArgument.untrusted("id", id));
            return;
        }

        plugin.runtime().holograms().delete(id);
        GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_DELETED, MessageArgument.untrusted("id", id));
    }

    @Director(name = "addline", sync = true, descriptionKey = "command.help.hologram.addline", description = "Append a line to a hologram")
    public void addline(@Param(name = "sender", contextual = true) CommandSender sender,
                        @Param(name = "id", descriptionKey = "command.help.hologram.addline.id", description = "Hologram id") String id,
                        @Param(name = "text", descriptionKey = "command.help.hologram.addline.text", description = "Line text; quote it to include spaces") String text) {
        if (GlossCommandMessages.denied(sender, "gloss.holograms.edit")) {
            return;
        }
        AnchoredHologram hologram = find(sender, id);
        if (hologram == null) {
            return;
        }

        hologram.addLine(text);
        GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_LINE_ADDED,
                MessageArgument.trusted("line", hologram.lines().size()),
                MessageArgument.untrusted("id", id));
    }

    @Director(name = "setline", sync = true, descriptionKey = "command.help.hologram.setline", description = "Replace a hologram line")
    public void setline(@Param(name = "sender", contextual = true) CommandSender sender,
                        @Param(name = "id", descriptionKey = "command.help.hologram.setline.id", description = "Hologram id") String id,
                        @Param(name = "line", descriptionKey = "command.help.hologram.setline.line", description = "Line number, starting at 1") int line,
                        @Param(name = "text", descriptionKey = "command.help.hologram.setline.text", description = "Line text; quote it to include spaces") String text) {
        if (GlossCommandMessages.denied(sender, "gloss.holograms.edit")) {
            return;
        }
        AnchoredHologram hologram = find(sender, id);
        if (hologram == null) {
            return;
        }
        if (outOfRange(sender, hologram, id, line)) {
            return;
        }

        hologram.setLine(line - 1, text);
        GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_LINE_SET,
                MessageArgument.trusted("line", line),
                MessageArgument.untrusted("id", id));
    }

    @Director(name = "removeline", sync = true, descriptionKey = "command.help.hologram.removeline", description = "Remove a hologram line")
    public void removeline(@Param(name = "sender", contextual = true) CommandSender sender,
                           @Param(name = "id", descriptionKey = "command.help.hologram.removeline.id", description = "Hologram id") String id,
                           @Param(name = "line", descriptionKey = "command.help.hologram.removeline.line", description = "Line number, starting at 1") int line) {
        if (GlossCommandMessages.denied(sender, "gloss.holograms.edit")) {
            return;
        }
        AnchoredHologram hologram = find(sender, id);
        if (hologram == null) {
            return;
        }
        if (outOfRange(sender, hologram, id, line)) {
            return;
        }

        hologram.removeLine(line - 1);
        GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_LINE_REMOVED,
                MessageArgument.trusted("line", line),
                MessageArgument.untrusted("id", id));
    }

    @Director(name = "clear", sync = true, descriptionKey = "command.help.hologram.clear", description = "Remove every line from a hologram")
    public void clear(@Param(name = "sender", contextual = true) CommandSender sender,
                      @Param(name = "id", descriptionKey = "command.help.hologram.clear.id", description = "Hologram id") String id) {
        if (GlossCommandMessages.denied(sender, "gloss.holograms.edit")) {
            return;
        }
        AnchoredHologram hologram = find(sender, id);
        if (hologram == null) {
            return;
        }

        hologram.clearLines();
        GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_CLEARED, MessageArgument.untrusted("id", id));
    }

    @Director(name = "movehere", sync = true, origin = DirectorOrigin.PLAYER, descriptionKey = "command.help.hologram.movehere", description = "Move a hologram to your location")
    public void movehere(@Param(name = "player", contextual = true) Player player,
                         @Param(name = "id", descriptionKey = "command.help.hologram.movehere.id", description = "Hologram id") String id) {
        if (GlossCommandMessages.denied(player, "gloss.holograms.move")) {
            return;
        }
        AnchoredHologram hologram = find(player, id);
        if (hologram == null) {
            return;
        }

        hologram.teleport(player.getLocation());
        GlossCommandMessages.send(player, GlossMessages.HOLOGRAM_MOVED, MessageArgument.untrusted("id", id));
    }

    @Director(name = "move", sync = true, descriptionKey = "command.help.hologram.move", description = "Offset a hologram by relative block distances")
    public void move(@Param(name = "sender", contextual = true) CommandSender sender,
                     @Param(name = "id", descriptionKey = "command.help.hologram.move.id", description = "Hologram id") String id,
                     @Param(name = "x", defaultValue = "0", descriptionKey = "command.help.hologram.move.x", description = "Relative X offset in blocks") double x,
                     @Param(name = "y", defaultValue = "0", descriptionKey = "command.help.hologram.move.y", description = "Relative Y offset in blocks") double y,
                     @Param(name = "z", defaultValue = "0", descriptionKey = "command.help.hologram.move.z", description = "Relative Z offset in blocks") double z) {
        if (GlossCommandMessages.denied(sender, "gloss.holograms.move")) {
            return;
        }
        AnchoredHologram hologram = find(sender, id);
        if (hologram == null) {
            return;
        }

        Location location = loaded(sender, hologram, id);
        if (location == null) {
            return;
        }
        hologram.teleport(location.add(x, y, z));
        GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_OFFSET,
                MessageArgument.untrusted("id", id),
                MessageArgument.trusted("x", x),
                MessageArgument.trusted("y", y),
                MessageArgument.trusted("z", z));
    }

    @Director(name = "tp", sync = true, origin = DirectorOrigin.PLAYER, descriptionKey = "command.help.hologram.tp", description = "Teleport yourself to a hologram")
    public void tp(@Param(name = "player", contextual = true) Player player,
                   @Param(name = "id", descriptionKey = "command.help.hologram.tp.id", description = "Hologram id") String id) {
        if (GlossCommandMessages.denied(player, "gloss.holograms.teleport")) {
            return;
        }
        AnchoredHologram hologram = find(player, id);
        if (hologram == null) {
            return;
        }

        Location location = loaded(player, hologram, id);
        if (location == null) {
            return;
        }
        plugin.runtime().scheduler().teleport(player, location);
        GlossCommandMessages.send(player, GlossMessages.HOLOGRAM_TELEPORTED, MessageArgument.untrusted("id", id));
    }

    @Director(name = "list", descriptionKey = "command.help.hologram.list", description = "List holograms; click one to teleport")
    public void list(@Param(name = "sender", contextual = true) CommandSender sender,
                     @Param(name = "page", defaultValue = "1", descriptionKey = "command.help.arg.list_page", description = "One-based list page") int page) {
        List<AnchoredHologram> holograms = plugin.runtime().holograms().all();
        if (holograms.isEmpty()) {
            GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_LIST_EMPTY);
            return;
        }

        DirectorMiniMenu.Theme theme = GlossCommandService.menuTheme();
        String hover = DirectorMiniMenu.escapeText(GlossLocalization.globalDirectorText(GlossMessages.HOLOGRAM_LIST_HOVER, MessageArgs.empty()));
        List<String> entries = new ArrayList<>(holograms.size());
        for (AnchoredHologram hologram : holograms) {
            entries.add(renderListEntry(hologram, theme, hover));
        }
        DirectorMiniMenu.deliver(sender, GlossCommandPager.menu(LIST_COMMAND, entries, page, LIST_COMMAND, theme));
    }

    @Director(name = "info", descriptionKey = "command.help.hologram.info", description = "Show a hologram's location and lines")
    public void info(@Param(name = "sender", contextual = true) CommandSender sender,
                     @Param(name = "id", descriptionKey = "command.help.hologram.info.id", description = "Hologram id") String id) {
        AnchoredHologram hologram = find(sender, id);
        if (hologram == null) {
            return;
        }

        Location location = loaded(sender, hologram, id);
        if (location != null) {
            GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_INFO_HEADER,
                    MessageArgument.untrusted("id", id),
                    MessageArgument.untrusted("world", location.getWorld().getName()),
                    MessageArgument.trusted("x", location.getBlockX()),
                    MessageArgument.trusted("y", location.getBlockY()),
                    MessageArgument.trusted("z", location.getBlockZ()));
        }
        GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_INFO_ORIENTATION,
                MessageArgument.trusted("scale", hologram.style().scaleX() + "/" + hologram.style().scaleY() + "/" + hologram.style().scaleZ()),
                MessageArgument.trusted("billboard", hologram.style().billboard().name()),
                MessageArgument.trusted("yaw", hologram.yaw()),
                MessageArgument.trusted("pitch", hologram.pitch()));
        List<String> lines = hologram.lines();
        for (int index = 0; index < lines.size(); index++) {
            GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_INFO_LINE,
                    MessageArgument.trusted("line", index + 1),
                    MessageArgument.trusted("text", lines.get(index)));
        }
    }

    @Director(name = "orient", sync = true, descriptionKey = "command.help.hologram.orient", description = "Set how a hologram turns to face viewers")
    public void orient(@Param(name = "sender", contextual = true) CommandSender sender,
                       @Param(name = "id", descriptionKey = "command.help.hologram.orient.id", description = "Hologram id") String id,
                       @Param(name = "billboard", defaultValue = "CENTER", descriptionKey = "command.help.hologram.orient.billboard", description = "CENTER, VERTICAL, HORIZONTAL or FIXED") String billboard,
                       @Param(name = "yaw", defaultValue = "0", descriptionKey = "command.help.hologram.orient.yaw", description = "Facing yaw in degrees, -180 to 180") double yaw,
                       @Param(name = "pitch", defaultValue = "0", descriptionKey = "command.help.hologram.orient.pitch", description = "Facing pitch in degrees, -90 to 90") double pitch) {
        if (GlossCommandMessages.denied(sender, "gloss.holograms.edit")) {
            return;
        }
        AnchoredHologram hologram = find(sender, id);
        if (hologram == null) {
            return;
        }

        String mode = HologramDoc.normalizeBillboard(billboard);
        if (mode == null) {
            GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_BILLBOARD_UNKNOWN,
                    MessageArgument.untrusted("billboard", billboard),
                    MessageArgument.trusted("options", String.join(", ", HologramDoc.BILLBOARDS)));
            return;
        }
        if (angleOutOfRange(sender, "yaw", yaw, HologramDoc.MAX_YAW_DEGREES)
                || angleOutOfRange(sender, "pitch", pitch, HologramDoc.MAX_PITCH_DEGREES)) {
            return;
        }

        hologram.setStyle(hologram.style().withBillboard(IconBillboard.valueOf(mode)));
        hologram.setOrientation(yaw, pitch);
        GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_ORIENTED,
                MessageArgument.untrusted("id", id),
                MessageArgument.trusted("billboard", mode),
                MessageArgument.trusted("yaw", yaw),
                MessageArgument.trusted("pitch", pitch));
    }

    @Director(name = "rendertext", sync = true, origin = DirectorOrigin.PLAYER, descriptionKey = "command.help.hologram.rendertext", description = "Create a natively scaled text hologram")
    public void rendertext(@Param(name = "player", contextual = true) Player player,
                           @Param(name = "id", descriptionKey = "command.help.hologram.rendertext.id", description = "Unique hologram id") String id,
                           @Param(name = "text", descriptionKey = "command.help.hologram.rendertext.text", description = "Text to display; quote it to include spaces") String text,
                           @Param(name = "scale", defaultValue = "1", descriptionKey = "command.help.hologram.rendertext.scale", description = "TextDisplay scale multiplier") double scale) {
        if (GlossCommandMessages.denied(player, "gloss.holograms.create")) {
            return;
        }
        if (plugin.runtime().holograms().has(id)) {
            GlossCommandMessages.send(player, GlossMessages.HOLOGRAM_EXISTS, MessageArgument.untrusted("id", id));
            return;
        }

        if (text == null || text.isBlank()) {
            GlossCommandMessages.send(player, GlossMessages.HOLOGRAM_TEXT_EMPTY);
            return;
        }
        if (!HologramDoc.scaleInRange(scale)) {
            GlossCommandMessages.send(player, GlossMessages.HOLOGRAM_SCALE_OUT_OF_RANGE,
                    MessageArgument.trusted("value", scale),
                    MessageArgument.trusted("minimum", HologramDoc.MIN_SCALE),
                    MessageArgument.trusted("maximum", HologramDoc.MAX_SCALE));
            return;
        }

        AnchoredHologram hologram = plugin.runtime().holograms().create(id, player.getLocation());
        hologram.setStyle(hologram.style().withScale((float) scale, (float) scale, (float) scale));
        hologram.setLines(List.of(text));
        GlossCommandMessages.send(player, GlossMessages.HOLOGRAM_RENDERED,
                MessageArgument.untrusted("id", id),
                MessageArgument.trusted("scale", scale));
    }

    @Director(name = "page", sync = true, descriptionKey = "command.help.hologram.page", description = "Move a viewer to a hologram page")
    public void page(@Param(name = "sender", contextual = true) CommandSender sender,
                     @Param(name = "id", descriptionKey = "command.help.hologram.info.id", description = "Hologram id") String id,
                     @Param(name = "page", descriptionKey = "command.help.hologram.page.page", description = "Page id, next or prev") String page,
                     @Param(name = "player", defaultValue = "", descriptionKey = "command.help.hologram.page.player", description = "Viewer name; blank uses you") String playerName) {
        if (GlossCommandMessages.denied(sender, "gloss.holograms.edit")) {
            return;
        }
        if (find(sender, id) == null) {
            return;
        }
        Player viewer = playerName.isBlank()
                ? (sender instanceof Player self ? self : null)
                : Bukkit.getPlayerExact(playerName);
        if (viewer == null) {
            GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_PAGE_PLAYER_MISSING,
                    MessageArgument.untrusted("player", playerName));
            return;
        }
        if (!plugin.runtime().holograms().setPage(id, viewer.getUniqueId(), page)) {
            GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_PAGE_UNKNOWN,
                    MessageArgument.untrusted("id", id),
                    MessageArgument.untrusted("page", page));
            return;
        }
        GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_PAGE_SET,
                MessageArgument.untrusted("player", viewer.getName()),
                MessageArgument.untrusted("page", plugin.runtime().holograms().viewerPage(id, viewer.getUniqueId())),
                MessageArgument.untrusted("id", id));
    }

    @Director(name = "actions", descriptionKey = "command.help.hologram.actions", description = "List the actions a hologram runs on click")
    public void actions(@Param(name = "sender", contextual = true) CommandSender sender,
                        @Param(name = "id", descriptionKey = "command.help.hologram.info.id", description = "Hologram id") String id) {
        if (find(sender, id) == null) {
            return;
        }
        List<MenuActionData> actions = plugin.runtime().holograms().actions(id);
        if (actions.isEmpty()) {
            GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_ACTIONS_EMPTY,
                    MessageArgument.untrusted("id", id));
            return;
        }
        GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_ACTIONS_HEADER,
                MessageArgument.untrusted("id", id),
                MessageArgument.trusted("count", actions.size()));
        for (MenuActionData action : actions) {
            GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_ACTIONS_ENTRY,
                    MessageArgument.untrusted("kind", action.getType().getSerializedName()),
                    MessageArgument.untrusted("value", action.triggerOrDefault().name().toLowerCase(Locale.ROOT)));
        }
    }

    private AnchoredHologram find(CommandSender sender, String id) {
        AnchoredHologram hologram = plugin.runtime().holograms().get(id);
        if (hologram == null) {
            GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_MISSING, MessageArgument.untrusted("id", id));
        }
        return hologram;
    }

    /** The hologram's location, or null after telling the sender that the world its document names is not loaded. */
    private Location loaded(CommandSender sender, AnchoredHologram hologram, String id) {
        Location location = hologram.location();
        if (location != null && location.getWorld() != null) {
            return location;
        }
        GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_INFO_UNLOADED,
                MessageArgument.untrusted("id", id),
                MessageArgument.untrusted("world", plugin.runtime().holograms().worldName(id)));
        return null;
    }

    private boolean outOfRange(CommandSender sender, AnchoredHologram hologram, String id, int line) {
        int count = hologram.lines().size();
        if (line >= 1 && line <= count) {
            return false;
        }
        GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_LINE_OUT_OF_RANGE,
                MessageArgument.trusted("line", line),
                MessageArgument.untrusted("id", id),
                MessageArgument.trusted("count", count));
        return true;
    }

    private boolean angleOutOfRange(CommandSender sender, String axis, double angle, double limit) {
        if (HologramDoc.angleInRange(angle, limit)) {
            return false;
        }
        GlossCommandMessages.send(sender, GlossMessages.HOLOGRAM_ANGLE_OUT_OF_RANGE,
                MessageArgument.trusted("axis", axis),
                MessageArgument.trusted("value", angle),
                MessageArgument.trusted("limit", limit));
        return true;
    }

    private String renderListEntry(AnchoredHologram hologram, DirectorMiniMenu.Theme theme, String hover) {
        String display = DirectorMiniMenu.escapeText(hologram.id());
        String click = "/gloss hologram tp " + hologram.id().replace("'", "");
        String suffix = DirectorMiniMenu.escapeText(GlossLocalization.globalDirectorText(
                GlossMessages.HOLOGRAM_LIST_LINES,
                GlossLocalization.args(MessageArgument.trusted("count", hologram.lines().size()))));
        return "<hover:show_text:'" + hover + "'><click:run_command:'" + click + "'>"
                + "<" + theme.muted() + ">⇀</" + theme.muted() + "> "
                + "<gradient:" + theme.primaryLeft() + ":" + theme.primaryRight() + ">" + display + "</gradient>"
                + "</click></hover> <" + theme.description() + ">" + suffix + "</" + theme.description() + ">";
    }
}
