package art.arcane.gloss.hologram;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.service.VisibilityGovernor;
import art.arcane.gloss.api.HologramBox;
import art.arcane.gloss.api.HologramPresentation;
import art.arcane.gloss.api.IconDisplayStyle;
import art.arcane.volmlib.util.scheduling.FoliaScheduler;
import org.bukkit.Color;
import org.bukkit.Location;
import org.bukkit.World;
import org.bukkit.entity.Display;
import org.bukkit.entity.Player;
import org.bukkit.entity.TextDisplay;
import org.bukkit.util.Transformation;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import java.util.function.Supplier;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicBoolean;

public final class TextDisplayDecoration {
    private final HologramService service;
    private final Runnable visibilityChanged;
    private final Supplier<VisibilityGovernor.Surface> surface;
    private final ViewerDisplayBudget displayBudget;
    private final AtomicBoolean spawning = new AtomicBoolean();
    private final AtomicBoolean destroyed = new AtomicBoolean();
    private final Map<UUID, Player> visibleViewers = new ConcurrentHashMap<>();
    private volatile List<TextDisplay> displays = List.of();
    private volatile State state;

    public TextDisplayDecoration(Options options) {
        this.service = options.service();
        this.visibilityChanged = options.visibilityChanged();
        this.surface = options.surface();
        this.displayBudget = new ViewerDisplayBudget(service.plugin(), surface);
    }

    public record Options(HologramService service, Runnable visibilityChanged,
                          Supplier<VisibilityGovernor.Surface> surface) {
    }

    public List<TextDisplay> displays() {
        return displays;
    }

    public void update(Update update) {
        if (destroyed.get()) {
            return;
        }
        Location anchor = update.anchor();
        HologramPresentation presentation = update.presentation();
        IconDisplayStyle style = update.style();
        HologramBox box = update.box();
        int teleportTicks = update.teleportTicks();
        State previous = state;
        String layoutKey = HologramBoxLayout.layoutKey(update.text());
        if (previous != null && previous.anchor().equals(anchor) && previous.presentation().equals(presentation)
            && Objects.equals(previous.style(), style) && previous.box().equals(box)
            && previous.layoutKey().equals(layoutKey) && previous.teleportTicks() == teleportTicks) {
            return;
        }
        int lineWidth = style == null ? 16384 : style.lineWidth();
        int previousLineWidth = previous == null || previous.style() == null ? 16384 : previous.style().lineWidth();
        boolean sameLayout = previous != null && previous.layoutKey().equals(layoutKey) && previousLineWidth == lineWidth
            && previous.box().padding().equals(box.padding()) && previous.box().borderWidth().equals(box.borderWidth());
        HologramBoxLayout layout = sameLayout ? previous.layout() : HologramBoxLayout.measure(layoutKey, lineWidth, box);
        List<HologramBoxLayout.Part> parts = sameLayout && previous.box().equals(box)
            ? previous.parts() : layout.parts(box);
        State next = new State(anchor.clone(), presentation, style, box,
            layoutKey, layout, parts, teleportTicks);
        if (previous != null && !sameTopology(previous, next)) {
            removeDisplays(anchor);
        }
        List<TextDisplay> current = displays;
        if (next.parts().isEmpty()) {
            state = next;
            return;
        }
        if (current.isEmpty()) {
            spawn(next);
            return;
        }
        state = next;
        boolean appearanceChanged = previous == null || !previous.presentation().equals(next.presentation())
            || !Objects.equals(previous.style(), next.style())
            || !previous.box().equals(next.box()) || !previous.layout().equals(next.layout())
            || previous.teleportTicks() != next.teleportTicks();
        for (int index = 0; index < current.size(); index++) {
            TextDisplay display = current.get(index);
            HologramBoxLayout.Part part = next.parts().get(index);
            boolean moved = previous == null || !previous.anchor().equals(next.anchor());
            if (moved) {
                service.plugin().runtime().scheduler().teleport(display, next.anchor().clone());
            }
            if (!appearanceChanged) {
                continue;
            }
            Runnable apply = () -> {
                if (!destroyed.get() && state == next && display.isValid()) {
                    configure(display, next, part);
                }
            };
            if (FoliaScheduler.isOwnedByCurrentRegion(display)) {
                apply.run();
            } else {
                service.plugin().runtime().scheduler().runEntity(display, apply);
            }
        }
    }

    public void destroy(Location anchor) {
        if (!destroyed.compareAndSet(false, true)) {
            return;
        }
        visibleViewers.clear();
        displayBudget.close();
        removeDisplays(anchor);
    }

    public void forget(UUID viewerId) {
        visibleViewers.remove(viewerId);
        displayBudget.forget(viewerId);
    }

    public void setVisible(Player viewer, boolean visible) {
        if (!viewer.isOnline()) {
            forget(viewer.getUniqueId());
            return;
        }
        if (destroyed.get()) {
            return;
        }
        UUID viewerId = viewer.getUniqueId();
        if (visible) {
            visibleViewers.put(viewerId, viewer);
        } else {
            visibleViewers.remove(viewerId);
        }
        applyVisibility(viewer);
    }

    private void applyVisibility(Player viewer) {
        UUID viewerId = viewer.getUniqueId();
        FoliaScheduler.runEntity(service.plugin(), viewer, () -> {
            if (destroyed.get() || !viewer.isOnline()) {
                return;
            }
            boolean visible = visibleViewers.get(viewerId) == viewer;
            State current = state;
            Location location = viewer.getLocation();
            boolean detailed = current != null && location.getWorld() == current.anchor().getWorld()
                && service.plugin().runtime().governor().tier(viewer, surface.get(), location.distanceSquared(current.anchor()))
                == VisibilityGovernor.Tier.FULL;
            if (visible && detailed) {
                displayBudget.show(viewer, displays);
            } else {
                displayBudget.hide(viewer);
            }
        });
    }

    private static boolean sameTopology(State previous, State next) {
        return previous.parts().size() == next.parts().size()
            && (previous.box().backgroundArgb().argb() >>> 24 == 0)
            == (next.box().backgroundArgb().argb() >>> 24 == 0);
    }

    private void removeDisplays(Location anchor) {
        displayBudget.clear();
        List<TextDisplay> current;
        synchronized (this) {
            current = displays;
            displays = List.of();
        }
        for (TextDisplay display : current) {
            service.despawnEntity(display, anchor);
        }
    }

    private void spawn(State next) {
        if (!spawning.compareAndSet(false, true)) {
            return;
        }
        boolean scheduled = service.plugin().runtime().scheduler().runAt(next.anchor(), () -> {
            List<TextDisplay> created = new ArrayList<>(next.parts().size());
            try {
                World world = next.anchor().getWorld();
                if (destroyed.get() || !world.isChunkLoaded(next.anchor().getBlockX() >> 4,
                    next.anchor().getBlockZ() >> 4)) {
                    return;
                }
                for (HologramBoxLayout.Part part : next.parts()) {
                    created.add(world.spawn(next.anchor(), TextDisplay.class, display -> {
                        service.configureDisplay(display, false, Display.Billboard.CENTER);
                        display.setText(" ");
                        display.setTextOpacity((byte) 0);
                        DisplayVisibility.hideByDefault(display);
                        configure(display, next, part);
                    }));
                }
                synchronized (this) {
                    if (destroyed.get()) {
                        return;
                    }
                    displays = List.copyOf(created);
                    state = next;
                    created.clear();
                }
                for (Player viewer : visibleViewers.values()) {
                    applyVisibility(viewer);
                }
                visibilityChanged.run();
            } catch (RuntimeException failure) {
                Gloss.logExceptionStackThrottled(false, "text-display-box-spawn", failure,
                    "Failed to create a text display box.");
            } finally {
                for (TextDisplay display : created) {
                    service.despawnEntity(display, next.anchor());
                }
                spawning.set(false);
            }
        });
        if (!scheduled) {
            spawning.set(false);
        }
    }

    private static void configure(TextDisplay display, State state, HologramBoxLayout.Part part) {
        if (state.style() != null) {
            TextDisplayStyle.apply(display, state.style());
        }
        display.setAlignment(TextDisplay.TextAlignment.CENTER);
        display.setLineWidth(16384);
        display.setDefaultBackground(false);
        int color = part.color();
        double opacity = state.presentation().opacity() * (state.style() == null ? 1D : state.style().textOpacity() / 255D);
        int alpha = (int) Math.round((color >>> 24) * opacity);
        display.setBackgroundColor(Color.fromARGB(alpha << 24 | color & 0xFFFFFF));
        Transformation transform = state.layout().transform(part, state.presentation(), state.style());
        display.setInterpolationDuration(state.teleportTicks());
        if (state.teleportTicks() > 0) {
            DisplayMotion.applyTeleportDuration(display, state.teleportTicks());
            display.setInterpolationDelay(-1);
        }
        display.setTransformation(transform);
    }

    public record Update(Location anchor, HologramPresentation presentation, IconDisplayStyle style,
                         HologramBox box, String text, int teleportTicks) {
        public Update {
            anchor = Objects.requireNonNull(anchor).clone();
            presentation = Objects.requireNonNull(presentation);
            box = Objects.requireNonNull(box);
            text = Objects.requireNonNull(text);
        }
    }

    private record State(Location anchor, HologramPresentation presentation, IconDisplayStyle style,
                         HologramBox box, String layoutKey, HologramBoxLayout layout,
                         List<HologramBoxLayout.Part> parts, int teleportTicks) {
    }
}
