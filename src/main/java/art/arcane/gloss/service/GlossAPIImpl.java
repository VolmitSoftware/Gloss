package art.arcane.gloss.service;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.api.AnchoredHologram;
import art.arcane.gloss.api.GlossAPI;
import art.arcane.gloss.api.HoloMenu;
import art.arcane.gloss.api.HoloMenuHandle;
import art.arcane.gloss.api.Hologram;
import art.arcane.gloss.api.TemporaryHologram;
import art.arcane.gloss.api.TemporaryItem;
import art.arcane.gloss.api.TemporaryItemSpec;
import art.arcane.gloss.api.internal.GlossApiServiceImpl;
import org.bukkit.Location;
import org.bukkit.entity.Item;
import org.bukkit.entity.LivingEntity;
import org.bukkit.entity.Player;
import org.bukkit.plugin.Plugin;

import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

public final class GlossAPIImpl implements GlossAPI {
    private final Gloss plugin;
    private final TemporaryItemService temporaryItems;

    public GlossAPIImpl(Gloss plugin) {
        this.plugin = plugin;
        temporaryItems = new TemporaryItemService(plugin);
    }

    @Override
    public boolean refreshEntityOverlay(LivingEntity entity, int stackCount) {
        return plugin.runtime().entityOverlays().refreshStack(entity, stackCount);
    }

    @Override
    public void removeEntityOverlayStack(LivingEntity entity) {
        plugin.runtime().entityOverlays().removeStack(entity);
    }

    @Override
    public boolean updateEntityInsight(Plugin owner, Player viewer, LivingEntity target,
                                      List<String> details, long durationMs) {
        return plugin.runtime().entityOverlays().updateInsight(owner, viewer, target, details, durationMs);
    }

    @Override
    public void clearEntityInsight(Plugin owner, UUID viewerId) {
        plugin.runtime().entityOverlays().clearInsight(owner, viewerId);
    }

    @Override
    public void restrictEntityOverlays(Plugin owner, boolean restricted) {
        plugin.runtime().entityOverlays().restrict(owner, restricted);
    }

    @Override
    public HoloMenuHandle open(Plugin owner, Player player, HoloMenu menu) {
        return menus().open(owner, player, menu);
    }

    @Override
    public HoloMenuHandle open(Plugin owner, Player player, String menuId) {
        return menus().open(owner, player, menuId);
    }

    @Override
    public boolean close(Player player) {
        GlossApiServiceImpl service = plugin.runtime().getApiService();
        return service != null && service.close(player);
    }

    @Override
    public boolean isOpen(Player player) {
        GlossApiServiceImpl service = plugin.runtime().getApiService();
        return service != null && service.isOpen(player);
    }

    @Override
    public Set<String> menuIds() {
        GlossApiServiceImpl service = plugin.runtime().getApiService();
        return service == null ? Set.of() : service.menuIds();
    }

    private GlossApiServiceImpl menus() {
        GlossApiServiceImpl service = plugin.runtime().getApiService();
        if (service == null) {
            throw new IllegalStateException("Gloss menus are not enabled");
        }
        return service;
    }

    @Override
    public AnchoredHologram createHologram(String id, Location location) {
        return plugin.runtime().holograms().create(id, location);
    }

    @Override
    public Optional<AnchoredHologram> hologram(String id) {
        return Optional.ofNullable(plugin.runtime().holograms().get(id));
    }

    @Override
    public boolean hasHologram(String id) {
        return plugin.runtime().holograms().has(id);
    }

    @Override
    public void deleteHologram(String id) {
        plugin.runtime().holograms().delete(id);
    }

    @Override
    public List<AnchoredHologram> holograms() {
        return plugin.runtime().holograms().all();
    }

    @Override
    public TemporaryHologram createTemporaryHologram(String id, Location initial, long durationMs) {
        return plugin.runtime().holograms().createTemporary(id, initial, durationMs);
    }


    @Override
    public TemporaryItem createTemporaryItem(Plugin owner, Player viewer, TemporaryItemSpec spec) {
        return temporaryItems.create(owner, viewer, spec);
    }

    public void close() {
        temporaryItems.close();
    }

    @Override
    public String filter(Player player, String raw) {
        return plugin.runtime().text().render(player, raw);
    }

    @Override
    public void refreshDropName(Item item) {
        plugin.runtime().drops().refresh(item);
    }

    @Override
    public void refreshDropName(Item item, String bundleHeaderFormat, String bundleEntryFormat,
                                String bundleMoreFormat, int bundleEntryLimit) {
        plugin.runtime().drops().refresh(
            item, bundleHeaderFormat, bundleEntryFormat, bundleMoreFormat, bundleEntryLimit);
    }

    @Override
    public void removeDropPresentation(Item item) {
        plugin.runtime().drops().remove(item);
    }

    @Override
    public Optional<String> boardFor(Player player) {
        return plugin.runtime().boards().boardIdFor(player);
    }

    @Override
    public void setBoard(Player player, String boardId) {
        plugin.runtime().boards().setBoard(player, boardId);
    }

    @Override
    public void clearBoard(Player player) {
        plugin.runtime().boards().clearBoard(player);
    }

    @Override
    public void releaseBoard(Player player) {
        plugin.runtime().boards().releaseBoard(player);
    }

    @Override
    public void setTab(Player player, String header, String footer) {
        plugin.runtime().tablist().setTab(player, header, footer);
    }

    @Override
    public void resetTab(Player player) {
        plugin.runtime().tablist().resetTab(player);
    }
}

