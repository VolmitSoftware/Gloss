package art.arcane.gloss.hologram;

import art.arcane.volmlib.util.scheduling.FoliaScheduler;
import org.bukkit.entity.Entity;
import org.bukkit.entity.Player;
import org.bukkit.plugin.Plugin;

import java.util.function.BooleanSupplier;

/**
 * Per-viewer visibility changes for world entities on regionised servers. {@code Player#hideEntity}
 * and {@code Player#showEntity} read both the viewer and the entity, so Folia only accepts them on a
 * thread that owns both. A viewer that teleported away no longer shares a region with the entity.
 */
public final class RegionVisibility {
    private static final long RETRY_TICKS = 20L;

    private RegionVisibility() {
    }

    public static boolean owned(Entity entity) {
        return FoliaScheduler.isOwnedByCurrentRegion(entity);
    }

    /**
     * Runs {@code change} now when the current region owns {@code entity}, otherwise once the viewer
     * shares a region with it again. Must be called on the viewer's thread. The change is dropped when
     * the viewer leaves, the entity is removed (the server then forgets its visibility state itself)
     * or {@code stillWanted}, which is only asked before a retry, turns false.
     */
    public static void apply(Plugin plugin, Player viewer, Entity entity, BooleanSupplier stillWanted, Runnable change) {
        if (!viewer.isOnline() || entity.isDead()) {
            return;
        }
        if (owned(entity)) {
            change.run();
            return;
        }
        FoliaScheduler.runEntity(plugin, viewer, () -> {
            if (stillWanted.getAsBoolean()) {
                apply(plugin, viewer, entity, stillWanted, change);
            }
        }, RETRY_TICKS);
    }
}
