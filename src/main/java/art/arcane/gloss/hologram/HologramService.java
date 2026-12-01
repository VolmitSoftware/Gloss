package art.arcane.gloss.hologram;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.menu.DisplayEntityManager;
import art.arcane.gloss.service.VisibilityGovernor;
import art.arcane.gloss.animation.AnimationService;
import art.arcane.gloss.api.AnchoredHologram;
import art.arcane.gloss.api.TemporaryHologram;
import art.arcane.gloss.doc.DocumentDelta;
import art.arcane.gloss.doc.DocumentRegistry;
import art.arcane.gloss.doc.DocumentReviser;
import art.arcane.gloss.doc.DocumentStore;
import art.arcane.gloss.doc.GlossDocument;
import art.arcane.gloss.config.action.MenuActionData;
import art.arcane.gloss.doc.RegistryOwner;
import art.arcane.gloss.interaction.InteractionHitboxService;
import art.arcane.gloss.interaction.InteractionTarget;
import art.arcane.gloss.menu.action.MenuAction;
import art.arcane.gloss.particle.ParticleService;
import art.arcane.gloss.text.TextDisplayLayout;
import art.arcane.gloss.text.TextPipeline;
import art.arcane.gloss.util.common.TextUtils;
import art.arcane.volmlib.util.entity.StackExclusion;
import art.arcane.volmlib.util.localization.LanguageAudience;
import art.arcane.volmlib.util.scheduling.FoliaScheduler;
import art.arcane.volmlib.util.scheduling.SchedulerUtils;
import com.github.retrooper.packetevents.PacketEvents;
import com.github.retrooper.packetevents.event.PacketListenerAbstract;
import com.github.retrooper.packetevents.event.PacketListenerCommon;
import com.github.retrooper.packetevents.event.PacketListenerPriority;
import com.github.retrooper.packetevents.event.PacketSendEvent;
import com.github.retrooper.packetevents.netty.buffer.ByteBufHelper;
import com.github.retrooper.packetevents.protocol.packettype.PacketType;
import org.bukkit.Bukkit;
import org.bukkit.Chunk;
import org.bukkit.Location;
import org.bukkit.NamespacedKey;
import org.bukkit.World;
import org.bukkit.entity.Display;
import org.bukkit.entity.Entity;
import org.bukkit.entity.Player;
import org.bukkit.entity.TextDisplay;
import org.bukkit.event.EventHandler;
import org.bukkit.event.EventPriority;
import org.bukkit.event.HandlerList;
import org.bukkit.event.Listener;
import org.bukkit.event.player.PlayerChangedWorldEvent;
import org.bukkit.event.player.PlayerJoinEvent;
import org.bukkit.event.player.PlayerMoveEvent;
import org.bukkit.event.player.PlayerQuitEvent;
import org.bukkit.event.player.PlayerRespawnEvent;
import org.bukkit.event.player.PlayerTeleportEvent;
import org.bukkit.event.vehicle.VehicleEnterEvent;
import org.bukkit.event.vehicle.VehicleExitEvent;
import org.bukkit.event.vehicle.VehicleMoveEvent;
import org.bukkit.event.world.EntitiesLoadEvent;
import org.bukkit.persistence.PersistentDataType;

import java.io.File;
import java.io.IOException;
import java.util.ArrayList;
import java.util.Collections;
import java.util.IdentityHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Queue;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.RejectedExecutionException;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicLong;
import java.util.function.UnaryOperator;
import java.util.function.Consumer;
import java.util.function.BiConsumer;
import java.util.function.Predicate;
import java.util.logging.Level;

public final class HologramService implements RegistryOwner {
    private static final String DISPLAY_TAG = "gloss_display";
    private static final int NO_TASK = -1;
    private static final int ANIMATION_REFRESH_INTERVAL_TICKS = 1;
    private static final long LEASE_SWEEP_INTERVAL_NANOS = TimeUnit.SECONDS.toNanos(10L);
    private static final int VIEWER_RECONCILE_BATCH = 32;
    private static final int STARTUP_PURGE_BATCH = 32;

    private enum FileMutationKind {
        WRITE,
        DELETE
    }

    private record FileMutation(String id, FileMutationKind kind, HologramDoc doc) {
    }

    private record ChunkPurge(World world, int chunkX, int chunkZ) {
    }

    private record DisplayIdentity(UUID uuid, int entityId) {
    }

    private record TrackedDisplay(String workKey, DisplayTracking tracking) {
    }

    private static final DocumentReviser<HologramDoc> REVISER = new DocumentReviser<>() {
        @Override
        public long revisionOf(HologramDoc value) {
            return value.revision();
        }

        @Override
        public HologramDoc withRevision(HologramDoc value, long revision) {
            return value.withRevision(revision);
        }
    };

    private long persistentTick;
    private final Gloss plugin;
    private final NamespacedKey markerKey;
    private final DocumentRegistry<HologramDoc> registry;
    private final DocumentStore<HologramDoc> store;
    private final Map<String, PersistentHologram> holograms;
    private final Set<TemporaryHologramDisplay> temporaries;
    private final Map<UUID, TextDisplay> leased;
    private final Map<Integer, TrackedDisplay> displayTracking = new ConcurrentHashMap<>();
    private final Map<TextDisplay, DisplayIdentity> displayIdentities = Collections.synchronizedMap(new IdentityHashMap<>());
    private PacketListenerCommon trackingListener;
    private final HologramViewerIndex viewerIndex;
    private final Map<String, List<InteractionHitboxService.Handle>> hitboxHandles = new ConcurrentHashMap<>();
    private final Set<PersistentHologram> persistentTicks;
    private final Map<UUID, ViewerWorkQueue> viewerWorkQueues;
    private final Map<String, FileMutation> pendingFileMutations;
    private final Queue<ChunkPurge> startupChunkPurges;
    private final ExecutorService fileExecutor;
    private final HologramListener listener;
    private final AtomicBoolean driverReconcileQueued;
    private final AtomicBoolean fileDrainQueued;
    private final AtomicLong viewerWorkDispatches;
    private final AtomicLong fileDrainSubmissions;
    private int driverTaskId;
    private int fastDriverTaskId;
    private int driverIntervalTicks;
    private int temporaryTaskId;
    private int temporaryParticleTaskId;
    private int viewerReconcileTaskId;
    private int startupPurgeTaskId;
    private volatile boolean driverRunning;
    private volatile long nextLeaseSweepNanos;

    public HologramService(Gloss plugin) {
        this.plugin = plugin;
        this.markerKey = new NamespacedKey(plugin, "hologram");
        File folder = new File(plugin.getDataFolder(), HologramDoc.KIND);
        this.store = new DocumentStore<>(HologramDoc.KIND, folder, REVISER);
        this.registry = DocumentRegistry.folder(HologramDoc.KIND, folder, HologramDoc::parse,
            HologramDoc::revision, store::isOwnWrite);
        this.holograms = new ConcurrentHashMap<>();
        this.temporaries = ConcurrentHashMap.newKeySet();
        this.leased = new ConcurrentHashMap<>();
        this.viewerIndex = new HologramViewerIndex();
        this.persistentTicks = ConcurrentHashMap.newKeySet();
        this.viewerWorkQueues = new ConcurrentHashMap<>();
        this.pendingFileMutations = new ConcurrentHashMap<>();
        this.startupChunkPurges = new ConcurrentLinkedQueue<>();
        this.fileExecutor = Executors.newSingleThreadExecutor(HologramService::createFileThread);
        this.listener = new HologramListener();
        this.driverReconcileQueued = new AtomicBoolean();
        this.fileDrainQueued = new AtomicBoolean();
        this.viewerWorkDispatches = new AtomicLong();
        this.fileDrainSubmissions = new AtomicLong();
        this.driverTaskId = NO_TASK;
        this.fastDriverTaskId = NO_TASK;
        this.driverIntervalTicks = NO_TASK;
        this.temporaryTaskId = NO_TASK;
        this.temporaryParticleTaskId = NO_TASK;
        this.viewerReconcileTaskId = NO_TASK;
        this.startupPurgeTaskId = NO_TASK;
    }

    public void enable() {
        loadAll();
        plugin.runtime().watchdog().register("holograms", this::pollRegistry);
        Bukkit.getPluginManager().registerEvents(listener, plugin);
        trackingListener = PacketEvents.getAPI().getEventManager().registerListener(
            new PacketListenerAbstract(PacketListenerPriority.MONITOR) {
                @Override
                public void onPacketSend(PacketSendEvent event) {
                    observeDisplayTracking(event);
                }
            });
        captureOnlineViewers();
        sweepLoadedChunks();
        startTasks();
        if (!holograms.isEmpty()) {
            Gloss.info("Loaded " + holograms.size() + " holograms.");
        }
    }

    public void disable() {
        plugin.runtime().watchdog().unregister("holograms");
        registry.close();
        stopTasks();
        HandlerList.unregisterAll(listener);
        if (trackingListener != null) {
            PacketEvents.getAPI().getEventManager().unregisterListener(trackingListener);
            trackingListener = null;
        }
        List<PersistentHologram> retiring = new ArrayList<>(holograms.values());
        holograms.clear();
        retirePersistentHolograms(retiring, "disable");
        retireTemporaryHolograms(new ArrayList<>(temporaries), "disable");
        flushFileMutations();
        shutdownFileExecutor();
        temporaries.clear();
        persistentTicks.clear();
        store.forgetAll();
        leased.clear();
        displayTracking.clear();
        displayIdentities.clear();
        viewerIndex.clear();
        viewerWorkQueues.clear();
    }

    public void reload() {
        stopTasks();
        List<PersistentHologram> retiring = new ArrayList<>(holograms.values());
        holograms.clear();
        retirePersistentHolograms(retiring, "reload");
        flushFileMutations();
        loadAll();
        startTasks();
    }

    public AnchoredHologram create(String id, Location location) {
        String safeId = requireSafeId(id);
        Objects.requireNonNull(location, "Hologram location may not be null.");
        PersistentHologram[] created = new PersistentHologram[1];
        PersistentHologram hologram = holograms.computeIfAbsent(safeId, key -> {
            created[0] = new PersistentHologram(this, key, location);
            return created[0];
        });
        if (hologram == created[0]) {
            persist(hologram);
            requestDriverIntervalReconcile();
        }

        return hologram;
    }

    public AnchoredHologram get(String id) {
        return id == null ? null : holograms.get(id);
    }

    public boolean has(String id) {
        return id != null && holograms.containsKey(id);
    }

    /** The world a hologram's document names, loaded or not, or an empty string for an unknown id. */
    public String worldName(String id) {
        PersistentHologram hologram = id == null ? null : holograms.get(id);
        return hologram == null ? "" : hologram.worldName();
    }

    public void delete(String id) {
        String safeId = requireSafeId(id);
        PersistentHologram[] removedHolder = new PersistentHologram[1];
        holograms.compute(safeId, (key, current) -> {
            removedHolder[0] = current;
            pendingFileMutations.put(key, new FileMutation(key, FileMutationKind.DELETE, null));
            return null;
        });
        scheduleFileDrain();
        PersistentHologram removed = removedHolder[0];
        if (removed != null) {
            removed.despawnAll();
            unregisterHitboxes(safeId);
            viewerIndex.forgetHologramPages(safeId);
            requestDriverIntervalReconcile();
        }
    }

    public List<AnchoredHologram> all() {
        return new ArrayList<AnchoredHologram>(holograms.values());
    }

    public TemporaryHologram createTemporary(String id, Location initial, long durationMs) {
        return createTemporary(id, initial, durationMs, null);
    }

    public TemporaryHologram createTemporary(String id, Location initial, long durationMs,
                                               Predicate<Player> viewerCondition) {
        TemporaryHologramDisplay temporary = new TemporaryHologramDisplay(this, id, initial, durationMs);
        if (viewerCondition != null) {
            temporary.setViewerCondition(viewerCondition);
        }
        temporaries.add(temporary);
        return temporary;
    }

    public void setVisibilityObserver(TemporaryHologram hologram, BiConsumer<UUID, Boolean> observer) {
        if (!(hologram instanceof TemporaryHologramDisplay display) || !temporaries.contains(display)) {
            throw new IllegalArgumentException("Temporary hologram does not belong to this service.");
        }
        display.setVisibilityObserver(observer);
    }

    public void setVisibilitySurface(TemporaryHologram hologram, VisibilityGovernor.Surface surface) {
        if (!(hologram instanceof TemporaryHologramDisplay display) || !temporaries.contains(display)) {
            throw new IllegalArgumentException("Temporary hologram does not belong to this service.");
        }
        display.setVisibilitySurface(surface);
    }

    public void setTextTransform(TemporaryHologram hologram, UnaryOperator<String> transform) {
        if (!(hologram instanceof TemporaryHologramDisplay display) || !temporaries.contains(display)) {
            throw new IllegalArgumentException("Temporary hologram does not belong to this service.");
        }
        display.setTextTransform(transform);
    }

    public void setViewDistance(TemporaryHologram hologram, double viewDistance) {
        if (!(hologram instanceof TemporaryHologramDisplay display) || !temporaries.contains(display)) {
            throw new IllegalArgumentException("Temporary hologram does not belong to this service.");
        }
        display.setViewDistance(viewDistance);
    }

    public void setRefresh(TemporaryHologram hologram, DisplayRefresh refresh) {
        if (hologram instanceof TemporaryHologramDisplay display) {
            display.setRefresh(refresh);
        }
    }

    public void setViewerCondition(TemporaryHologram hologram, Predicate<Player> condition) {
        if (!(hologram instanceof TemporaryHologramDisplay display) || !temporaries.contains(display)) {
            throw new IllegalArgumentException("Temporary hologram does not belong to this service.");
        }
        display.setViewerCondition(condition);
    }


    public int hologramCount() {
        return holograms.size();
    }

    public int spawnedHologramCount() {
        int spawned = 0;
        for (PersistentHologram hologram : holograms.values()) {
            if (hologram.hasSpawnedDisplay()) {
                spawned++;
            }
        }
        return spawned;
    }

    public int animatedTargetCount() {
        HologramAnimator animator = animator();
        int targets = animator == null ? 0 : animator.targetCount();
        for (PersistentHologram hologram : holograms.values()) {
            targets += hologram.tickAnimatedTargets();
        }
        for (TemporaryHologramDisplay temporary : temporaries) {
            targets += temporary.tickAnimatedTargets();
        }
        return targets;
    }

    public int temporaryCount() {
        return temporaries.size();
    }

    public int activeEntityCount() {
        return leased.size();
    }

    Gloss plugin() {
        return plugin;
    }

    HologramAnimator animator() {
        return plugin.runtime().animator();
    }

    double viewRange() {
        return plugin.runtime().cfg().holograms().viewRange();
    }

    boolean perViewerPlaceholders() {
        return plugin.runtime().cfg().holograms().perViewerPlaceholders();
    }

    boolean interpolatedMotion() {
        return plugin.runtime().cfg().holograms().interpolatedMotion();
    }

    int temporaryUpdateIntervalTicks() {
        return plugin.runtime().cfg().holograms().temporaryUpdateIntervalTicks();
    }

    int persistentUpdateIntervalTicks() {
        return persistentDriverInterval();
    }

    boolean highFrequencyAnimations() {
        return plugin.runtime().cfg().holograms().highFrequencyAnimations();
    }

    long animationGeneration() {
        AnimationService animations = plugin.runtime().animations();
        return animations == null ? 0L : animations.generation();
    }

    boolean animationFramesViewerSpecific(String raw) {
        AnimationService animations = plugin.runtime().animations();
        return animations != null && animations.framesViewerSpecific(raw);
    }

    boolean hasDynamicAnimationContent(List<String> lines) {
        AnimationService animations = plugin.runtime().animations();
        return animations == null || animations.hasDynamicAnimationContent(lines);
    }

    boolean hasFastDynamicAnimationContent(List<String> lines) {
        AnimationService animations = plugin.runtime().animations();
        return animations != null && animations.hasFastDynamicAnimationContent(lines);
    }

    boolean hasAnimatedContent(List<String> lines) {
        AnimationService animations = plugin.runtime().animations();
        return animations != null && animations.hasAnimatedContent(lines);
    }

    boolean isActive(PersistentHologram hologram) {
        return holograms.get(hologram.id()) == hologram;
    }

    void removeTemporary(TemporaryHologramDisplay temporary) {
        temporaries.remove(temporary);
    }

    void configureDisplay(TextDisplay display, boolean seeThrough, Display.Billboard billboard) {
        display.setPersistent(false);
        display.setBillboard(billboard);
        display.setViewRange(HologramMath.viewRangeMultiplier(plugin.runtime().cfg().holograms().viewRange()));
        display.setLineWidth(TextDisplayLayout.FULL_WIDTH);
        display.setSeeThrough(seeThrough);
        display.setShadowed(false);
        display.addScoreboardTag(DISPLAY_TAG);
        StackExclusion.exclude(display);
        display.getPersistentDataContainer().set(markerKey, PersistentDataType.BOOLEAN, true);
        DisplayIdentity identity = new DisplayIdentity(display.getUniqueId(), display.getEntityId());
        displayIdentities.put(display, identity);
        leased.put(identity.uuid(), display);
    }

    void trackDisplay(TextDisplay display, DisplayTracking tracking) {
        DisplayIdentity identity = Objects.requireNonNull(displayIdentities.get(display),
            "Display must be configured before tracking.");
        displayTracking.put(identity.entityId(),
            new TrackedDisplay("tracking:" + identity.entityId(), tracking));
    }

    /**
     * Spawn and destroy are among the highest-volume clientbound families on a busy server and this
     * listener sees all of them on the netty threads. Building a PacketEvents wrapper here would
     * decode the whole packet — and, once a wrapper exists for an event, PacketEvents re-encodes it
     * afterwards — purely to read a leading entity id that misses {@code displayTracking} almost
     * every time. The ids are read straight off the buffer and the reader index is put back.
     */
    private void observeDisplayTracking(PacketSendEvent event) {
        if (event.isCancelled() || displayTracking.isEmpty()) {
            return;
        }
        boolean spawn = event.getPacketType() == PacketType.Play.Server.SPAWN_ENTITY;
        if (!spawn && event.getPacketType() != PacketType.Play.Server.DESTROY_ENTITIES) {
            return;
        }

        readTrackedEntityIds(event.getByteBuf(), spawn, event.getPlayer(), event.getUser().getUUID());
    }

    /**
     * Spawn carries its entity id as the leading varint; destroy carries a varint count and that
     * many varint ids. The reader index goes back where it was, so the next handler in the pipeline
     * still sees an untouched packet.
     */
    void readTrackedEntityIds(Object buffer, boolean spawn, Player player, UUID playerId) {
        if (buffer == null || !ByteBufHelper.isReadable(buffer)) {
            return;
        }
        int readerIndex = ByteBufHelper.readerIndex(buffer);
        try {
            if (spawn) {
                displayTrackingChanged(ByteBufHelper.readVarInt(buffer), player, playerId, true);
                return;
            }
            int count = ByteBufHelper.readVarInt(buffer);
            for (int index = 0; index < count && ByteBufHelper.isReadable(buffer); index++) {
                displayTrackingChanged(ByteBufHelper.readVarInt(buffer), player, playerId, false);
            }
        } finally {
            ByteBufHelper.readerIndex(buffer, readerIndex);
        }
    }

    void displayTrackingChanged(int entityId, Player player, UUID playerId, boolean tracked) {
        TrackedDisplay entry = displayTracking.get(entityId);
        if (entry == null || player == null || playerId == null) {
            return;
        }
        runViewerWork(player, playerId, entry.workKey(), () -> {
            if (displayTracking.get(entityId) == entry) {
                entry.tracking().changed(player, tracked);
            }
        }, 1L);
    }

    interface DisplayTracking {
        void changed(Player player, boolean tracked);
    }

    void despawnEntity(TextDisplay entity, Location anchor) {
        if (entity == null) {
            return;
        }

        forgetDisplay(entity);
        boolean folia = plugin.runtime().scheduler().isFoliaThreading();
        Runnable removal = () -> {
            if (folia && FoliaScheduler.isStopping(plugin.getServer())) {
                return;
            }
            if (entity.isValid()) {
                entity.remove();
            }
        };
        boolean ownsThread = folia ? FoliaScheduler.isOwnedByCurrentRegion(entity) : FoliaScheduler.isPrimaryThread();
        if (ownsThread) {
            removal.run();
            return;
        }
        if (plugin.isEnabled()) {
            if (plugin.runtime().scheduler().runEntity(entity, removal)) {
                return;
            }
            if (anchor != null && plugin.runtime().scheduler().runAt(anchor, removal)) {
                return;
            }
        }
        if (!folia) {
            removal.run();
        }
    }

    void runEntity(Entity entity, Runnable action, Runnable retired) {
        Runnable retirement = once(retired);
        if (!FoliaScheduler.runEntity(plugin, entity, action, 0L, retirement)) {
            retirement.run();
        }
    }

    private void forgetDisplay(TextDisplay display) {
        DisplayIdentity identity = displayIdentities.remove(display);
        if (identity != null) {
            leased.remove(identity.uuid(), display);
            displayTracking.remove(identity.entityId());
        }
    }

    void runViewerWork(Player player, UUID playerId, String key, Runnable work) {
        runViewerWork(player, playerId, key, work, 0L);
    }

    void runViewerWork(Player player, UUID playerId, String key, Runnable work, long delayTicks) {
        if (delayTicks > 0L) {
            FoliaScheduler.runEntity(plugin, player,
                () -> runViewerWork(player, playerId, key, work), delayTicks,
                () -> prunePlayer(playerId));
            return;
        }
        ViewerWorkQueue existing = viewerWorkQueues.get(playerId);
        ViewerWorkQueue queue = existing == null
            ? viewerWorkQueues.computeIfAbsent(playerId, ignored -> new ViewerWorkQueue(this, playerId)) : existing;
        queue.tasks.put(key, work);
        if (!queue.scheduled.compareAndSet(false, true)) {
            return;
        }
        viewerWorkDispatches.incrementAndGet();
        if (FoliaScheduler.isOwnedByCurrentRegion(player)) {
            try {
                if (!plugin.isEnabled() || !player.isOnline() || !player.isValid()) {
                    retireViewerWork(playerId, queue);
                    return;
                }
                LanguageAudience.run(playerId, queue.drain);
            } catch (Throwable failure) {
                retireViewerWork(playerId, queue);
                Gloss.logExceptionStackThrottled(false, "hologram-viewer-refresh",
                    failure, "Hologram viewer refresh failed for %s.", playerId);
            }
            return;
        }
        Runnable retirement = once(() -> retireViewerWork(playerId, queue));
        if (!FoliaScheduler.runEntity(plugin, player, queue.drain, 0L, retirement)) {
            retirement.run();
        }
    }

    long viewerWorkDispatchCount() {
        return viewerWorkDispatches.get();
    }

    private void drainViewerWork(UUID playerId, ViewerWorkQueue queue) {
        while (true) {
            for (Map.Entry<String, Runnable> entry : queue.tasks.entrySet()) {
                Runnable work = entry.getValue();
                if (!queue.tasks.remove(entry.getKey(), work)) {
                    continue;
                }
                try {
                    work.run();
                } catch (Throwable failure) {
                    Gloss.logExceptionStackThrottled(false, "hologram-viewer-refresh", failure,
                        "Hologram viewer refresh failed for %s.", playerId);
                }
            }
            queue.scheduled.set(false);
            if (queue.tasks.isEmpty() || !queue.scheduled.compareAndSet(false, true)) {
                return;
            }
        }
    }

    private void retireViewerWork(UUID playerId, ViewerWorkQueue queue) {
        queue.tasks.clear();
        queue.scheduled.set(false);
        viewerWorkQueues.remove(playerId, queue);
    }

    void persist(PersistentHologram hologram) {
        if (!isActive(hologram)) {
            return;
        }
        HologramDoc doc = hologram.toDoc(hologram.nextRevision());
        String id = hologram.id();
        FileMutation mutation = new FileMutation(id, FileMutationKind.WRITE, doc);
        pendingFileMutations.compute(id, (key, current) -> {
            if (!isActive(hologram)) {
                return current;
            }
            return mutation;
        });
        if (pendingFileMutations.get(id) == mutation) {
            scheduleFileDrain();
        }
    }

    void persistentTextChanged() {
        requestDriverIntervalReconcile();
    }

    private void scheduleFileDrain() {
        if (!fileDrainQueued.compareAndSet(false, true)) {
            return;
        }
        fileDrainSubmissions.incrementAndGet();
        try {
            fileExecutor.execute(this::drainFileMutations);
        } catch (RejectedExecutionException rejected) {
            drainFileMutations();
        }
    }

    private void drainFileMutations() {
        try {
            while (true) {
                List<FileMutation> batch = new ArrayList<>(pendingFileMutations.values());
                if (batch.isEmpty()) {
                    return;
                }
                for (FileMutation mutation : batch) {
                    if (pendingFileMutations.get(mutation.id()) != mutation) {
                        continue;
                    }
                    applyFileMutation(mutation);
                    pendingFileMutations.remove(mutation.id(), mutation);
                }
            }
        } finally {
            fileDrainQueued.set(false);
            if (!pendingFileMutations.isEmpty()) {
                scheduleFileDrain();
            }
        }
    }

    private void applyFileMutation(FileMutation mutation) {
        try {
            if (mutation.kind() == FileMutationKind.DELETE) {
                store.delete(mutation.id());
            } else {
                store.write(mutation.id(), mutation.doc());
            }
        } catch (IOException failure) {
            Gloss.logExceptionStack(false, failure, "Failed to %s hologram %s.",
                mutation.kind() == FileMutationKind.DELETE ? "delete" : "save", mutation.id());
        }
    }

    int pendingFileMutationCount() {
        return pendingFileMutations.size();
    }

    long fileDrainSubmissionCount() {
        return fileDrainSubmissions.get();
    }

    private void shutdownFileExecutor() {
        fileExecutor.shutdown();
        try {
            if (fileExecutor.awaitTermination(5L, TimeUnit.SECONDS)) {
                return;
            }
            fileExecutor.shutdownNow();
            Gloss.warn("Timed out waiting for hologram file writes; interrupted the IO worker with %d "
                + "coalesced mutation(s) still pending.", pendingFileMutations.size());
            if (!fileExecutor.awaitTermination(1L, TimeUnit.SECONDS)) {
                Gloss.log(Level.SEVERE,
                    "Gloss hologram IO worker did not stop after interruption; it is a daemon and may outlive cleanup.");
            }
        } catch (InterruptedException interrupted) {
            fileExecutor.shutdownNow();
            Thread.currentThread().interrupt();
        }
    }

    private void flushFileMutations() {
        if (pendingFileMutations.isEmpty() && !fileDrainQueued.get()) {
            return;
        }
        scheduleFileDrain();
        CountDownLatch drained = new CountDownLatch(1);
        try {
            fileExecutor.execute(drained::countDown);
            if (!drained.await(5L, TimeUnit.SECONDS)) {
                Gloss.warn("Timed out waiting for pending hologram file writes before reload.");
            }
        } catch (RejectedExecutionException rejected) {
            drainFileMutations();
        } catch (InterruptedException interrupted) {
            Thread.currentThread().interrupt();
        }
    }

    private void retirePersistentHolograms(List<PersistentHologram> retiring, String operation) {
        Throwable firstFailure = null;
        int failures = 0;
        for (PersistentHologram hologram : retiring) {
            try {
                hologram.despawnAll();
            } catch (Throwable failure) {
                failures++;
                if (firstFailure == null) {
                    firstFailure = failure;
                } else {
                    firstFailure.addSuppressed(failure);
                }
            }
        }
        if (firstFailure != null) {
            Gloss.logExceptionStack(false, firstFailure,
                "Failed to retire %d of %d persistent holograms during %s.", failures, retiring.size(), operation);
        }
    }

    private void retireTemporaryHolograms(List<TemporaryHologramDisplay> retiring, String operation) {
        Throwable firstFailure = null;
        int failures = 0;
        for (TemporaryHologramDisplay temporary : retiring) {
            try {
                temporary.destroy();
            } catch (Throwable failure) {
                failures++;
                if (firstFailure == null) {
                    firstFailure = failure;
                } else {
                    firstFailure.addSuppressed(failure);
                }
            }
        }
        if (firstFailure != null) {
            Gloss.logExceptionStack(false, firstFailure,
                "Failed to retire %d of %d temporary holograms during %s.", failures, retiring.size(), operation);
        }
    }

    String renderStaticLines(List<String> lines) {
        return renderStaticLines(plugin.runtime().text(), lines);
    }

    /**
     * One display's legacy text. The lines are rendered, joined and converted as one string, so a
     * style or an open tag carries into the next line the way the client reads one text display.
     */
    public static String renderStaticLines(TextPipeline text, List<String> lines) {
        List<String> rendered = new ArrayList<>(lines.size());
        for (String line : lines) {
            rendered.add(text.renderParticleText(null, line).text());
        }
        return TextUtils.renderLegacy(String.join("\n", rendered));
    }

    private void startTasks() {
        driverRunning = true;
        driverIntervalTicks = persistentDriverInterval();
        driverTaskId = plugin.runtime().scheduler().sr(() -> driveHolograms(false), driverIntervalTicks);
        reconcileFastDriver();
        temporaryTaskId = plugin.runtime().scheduler().sr(this::driveTemporaries, plugin.runtime().cfg().holograms().temporaryUpdateIntervalTicks());
        temporaryParticleTaskId = plugin.runtime().scheduler().sr(this::driveTemporaryParticles, 1);
        viewerReconcileTaskId = plugin.runtime().scheduler().sr(this::reconcileViewers, 1);
    }

    private void stopTasks() {
        driverRunning = false;
        driverReconcileQueued.set(false);
        if (driverTaskId != NO_TASK) {
            plugin.runtime().scheduler().csr(driverTaskId);
            driverTaskId = NO_TASK;
        }
        if (fastDriverTaskId != NO_TASK) {
            plugin.runtime().scheduler().csr(fastDriverTaskId);
            fastDriverTaskId = NO_TASK;
        }
        driverIntervalTicks = NO_TASK;
        if (temporaryTaskId != NO_TASK) {
            plugin.runtime().scheduler().csr(temporaryTaskId);
            temporaryTaskId = NO_TASK;
        }
        if (temporaryParticleTaskId != NO_TASK) {
            plugin.runtime().scheduler().csr(temporaryParticleTaskId);
            temporaryParticleTaskId = NO_TASK;
        }
        if (viewerReconcileTaskId != NO_TASK) {
            plugin.runtime().scheduler().csr(viewerReconcileTaskId);
            viewerReconcileTaskId = NO_TASK;
        }
        if (startupPurgeTaskId != NO_TASK) {
            plugin.runtime().scheduler().csr(startupPurgeTaskId);
            startupPurgeTaskId = NO_TASK;
        }
        startupChunkPurges.clear();
    }

    private void driveHolograms(boolean fast) {
        if (!fast) {
            persistentTick += driverIntervalTicks > 0 ? driverIntervalTicks : persistentDriverInterval();
        }
        if (!plugin.runtime().cfg().holograms().enabled()) {
            if (!fast) {
                for (PersistentHologram hologram : holograms.values()) {
                    hologram.despawnAll();
                }
                sweepLeases();
            }
            return;
        }

        HologramTick tick = new HologramTick(viewerIndex);
        boolean partitioned = usesFastPartition();
        for (PersistentHologram hologram : holograms.values()) {
            if (partitioned && hologram.requiresFastRefresh() != fast) {
                continue;
            }
            if (fast || hologram.requiresFastRefresh() || hologram.refreshDue(persistentTick)) {
                schedulePersistentTick(hologram, tick);
            }
        }

        if (!fast) {
            sweepLeases();
        }
    }

    private void schedulePersistentTick(PersistentHologram hologram, HologramTick tick) {
        if (!driverRunning) {
            return;
        }
        if (!persistentTicks.add(hologram)) {
            return;
        }
        PersistentHologram.TickAnchor tickAnchor = hologram.tickAnchor();
        if (tickAnchor == null || tickAnchor.location().getWorld() == null) {
            persistentTicks.remove(hologram);
            hologram.despawnAll();
            return;
        }
        if (!viewerIndex.anyNearby(tickAnchor.location(), hologram.viewDistance())) {
            persistentTicks.remove(hologram);
            hologram.despawnAll();
            return;
        }
        Runnable update = () -> {
            try {
                if (driverRunning && plugin.runtime().cfg().holograms().enabled() && isActive(hologram)
                    && hologram.isCurrent(tickAnchor)) {
                    hologram.update(tick, tickAnchor);
                }
            } finally {
                persistentTicks.remove(hologram);
            }
        };
        if (!plugin.runtime().scheduler().runAt(tickAnchor.location(), update)) {
            persistentTicks.remove(hologram);
        }
    }

    private boolean usesFastPartition() {
        return (plugin.runtime().cfg().text().functions() || plugin.runtime().cfg().particles().enabled())
            && driverIntervalTicks > ANIMATION_REFRESH_INTERVAL_TICKS;
    }

    public void requestDriverIntervalReconcile() {
        if (!driverRunning || !plugin.isEnabled() || !driverReconcileQueued.compareAndSet(false, true)) {
            return;
        }
        if (!SchedulerUtils.runGlobal(plugin, () -> {
            driverReconcileQueued.set(false);
            reconcileDriverInterval();
        })) {
            driverReconcileQueued.set(false);
        }
    }

    private int persistentDriverInterval() {
        int interval = 0;
        for (PersistentHologram hologram : holograms.values()) {
            int next = hologram.refreshTicks();
            while (next != 0) {
                int remainder = interval % next;
                interval = next;
                next = remainder;
            }
        }
        return holograms.isEmpty() ? 10 : interval;
    }

    private void reconcileDriverInterval() {
        if (!driverRunning) {
            return;
        }
        int intervalTicks = persistentDriverInterval();
        if (driverTaskId != NO_TASK && driverIntervalTicks == intervalTicks) {
            reconcileFastDriver();
            return;
        }
        if (driverTaskId != NO_TASK) {
            plugin.runtime().scheduler().csr(driverTaskId);
        }
        driverTaskId = plugin.runtime().scheduler().sr(() -> driveHolograms(false), intervalTicks);
        driverIntervalTicks = intervalTicks;
        reconcileFastDriver();
    }

    private void reconcileFastDriver() {
        boolean required = usesFastPartition() && holograms.values().stream()
            .anyMatch(PersistentHologram::requiresFastRefresh);
        if (required && fastDriverTaskId == NO_TASK) {
            fastDriverTaskId = plugin.runtime().scheduler().sr(() -> driveHolograms(true),
                ANIMATION_REFRESH_INTERVAL_TICKS);
            return;
        }
        if (!required && fastDriverTaskId != NO_TASK) {
            plugin.runtime().scheduler().csr(fastDriverTaskId);
            fastDriverTaskId = NO_TASK;
        }
    }

    static int refreshIntervalTicks(List<String> lines, int configuredIntervalTicks) {
        for (String line : lines) {
            if (TextPipeline.requiresFastRefresh(line)) {
                return Math.min(configuredIntervalTicks, ANIMATION_REFRESH_INTERVAL_TICKS);
            }
        }
        return configuredIntervalTicks;
    }

    private void driveTemporaries() {
        DisplayEntityManager.pumpRetirements();
        boolean enabled = plugin.runtime().cfg().holograms().enabled();
        HologramTick tick = new HologramTick(viewerIndex);
        for (TemporaryHologramDisplay temporary : temporaries) {
            temporary.scheduleDrive(tick, enabled);
        }
    }

    private void driveTemporaryParticles() {
        if (!plugin.runtime().cfg().particles().enabled()) {
            return;
        }
        HologramTick tick = new HologramTick(viewerIndex);
        for (TemporaryHologramDisplay temporary : temporaries) {
            temporary.emitParticles(tick);
        }
    }

    InteractionHitboxService interaction() {
        return plugin.runtime().laneServices() == null ? null : plugin.runtime().service(InteractionHitboxService.class);
    }

    boolean isBedrock(UUID viewerId) {
        return plugin.runtime().bedrock() != null && plugin.runtime().bedrock().isBedrock(viewerId);
    }

    /** The page a viewer is reading of one hologram, or null while they are on the first page. */
    public String viewerPage(String hologramId, UUID viewerId) {
        return viewerIndex.page(viewerId, hologramId);
    }

    /**
     * Moves a viewer to {@code target}, which may be a page id, {@code next} or {@code prev}.
     *
     * @return false when the hologram is not paged or the target names no page
     */
    public boolean setPage(String hologramId, UUID viewerId, String target) {
        PersistentHologram hologram = holograms.get(hologramId);
        if (hologram == null) {
            return false;
        }
        String resolved = HologramPage.resolve(hologram.visiblePages(viewerId), viewerIndex.page(viewerId, hologramId), target);
        if (resolved == null) {
            return false;
        }
        viewerIndex.setPage(viewerId, hologramId, resolved);
        return true;
    }

    /** The page ids a hologram declares, empty when it is not paged. */
    public List<String> pageIds(String hologramId) {
        PersistentHologram hologram = holograms.get(hologramId);
        if (hologram == null) {
            return List.of();
        }
        List<String> ids = new ArrayList<>(hologram.pages().size());
        for (HologramPage page : hologram.pages()) {
            ids.add(page.id());
        }
        return List.copyOf(ids);
    }

    /** The actions a hologram runs on click, in document order. */
    public List<MenuActionData> actions(String hologramId) {
        PersistentHologram hologram = holograms.get(hologramId);
        return hologram == null ? List.of() : hologram.actions();
    }

    void forgetStalePages(String hologramId, List<HologramPage> pages) {
        Set<String> valid = new java.util.HashSet<>(pages.size() * 2);
        for (HologramPage page : pages) {
            valid.add(page.id());
        }
        viewerIndex.retainPages(hologramId, valid);
    }

    /** Re-registers the interaction boxes a hologram offers after its document changed. */
    void hologramContentChanged(PersistentHologram hologram) {
        InteractionHitboxService interaction = interaction();
        if (interaction == null) {
            return;
        }
        unregisterHitboxes(hologram.id(), interaction);
        if (hologram.actions().isEmpty()) {
            return;
        }
        HologramDoc.Hitbox box = hologram.hitboxOrDefault();
        List<InteractionHitboxService.Handle> handles = new ArrayList<>();
        if (box.perLine()) {
            int rows = hologram.rowCount();
            for (int row = 0; row < rows; row++) {
                handles.add(interaction.register(hitboxTarget(hologram, box, row)));
            }
        } else {
            handles.add(interaction.register(hitboxTarget(hologram, box, -1)));
        }
        hitboxHandles.put(hologram.id(), List.copyOf(handles));
    }

    private InteractionTarget hitboxTarget(PersistentHologram hologram, HologramDoc.Hitbox box, int row) {
        String hologramId = hologram.id();
        String componentId = row < 0 ? "hologram" : "line:" + row;
        int rows = Math.max(1, hologram.rowCount());
        double height = box.height();
        double offset = row < 0 ? 0.0D : height * (rows - 1) / 2.0D - height * row;
        List<MenuAction<?>> actions = MenuAction.resolve(hologram.actions(), "hologram:" + hologramId, componentId);
        HologramActionContext.Pages pages = new ServicePages(hologramId);
        return new InteractionTarget("hologram:" + hologramId, hologramId + "/" + componentId,
            () -> hitboxOrigin(hologram, offset, height), box.width().floatValue(), (float) height, actions,
            (player, trigger) -> new HologramActionContext(hologramId, pages, row, player, trigger),
            () -> holograms.get(hologramId) == hologram,
            new InteractionTarget.Visibility(VisibilityGovernor.Surface.HOLOGRAM, hologram::shownTo));
    }

    private Location hitboxOrigin(PersistentHologram hologram, double offset, double height) {
        Location anchor = hologram.location();
        return anchor == null ? null : anchor.add(0.0D, offset - height / 2.0D, 0.0D);
    }

    private void unregisterHitboxes(String hologramId, InteractionHitboxService interaction) {
        List<InteractionHitboxService.Handle> removed = hitboxHandles.remove(hologramId);
        if (removed == null) {
            return;
        }
        for (InteractionHitboxService.Handle handle : removed) {
            interaction.unregister(handle);
        }
    }

    private void unregisterHitboxes(String hologramId) {
        InteractionHitboxService interaction = interaction();
        if (interaction != null) {
            unregisterHitboxes(hologramId, interaction);
        } else {
            hitboxHandles.remove(hologramId);
        }
    }

    private final class ServicePages implements HologramActionContext.Pages {
        private final String hologramId;

        private ServicePages(String hologramId) {
            this.hologramId = hologramId;
        }

        @Override
        public List<HologramPage> pages() {
            PersistentHologram hologram = holograms.get(hologramId);
            return hologram == null ? List.of() : hologram.pages();
        }

        @Override
        public String current(UUID viewerId) {
            return viewerIndex.page(viewerId, hologramId);
        }

        @Override
        public void select(UUID viewerId, String pageId) {
            viewerIndex.setPage(viewerId, hologramId, pageId);
        }
    }

    public boolean forEachNearbyViewer(Location anchor, double rangeSquared, Consumer<Player> action) {
        World world = anchor.getWorld();
        if (world == null || rangeSquared < 0.0D || !Double.isFinite(rangeSquared)) {
            return false;
        }
        for (HologramTick.Viewer viewer : viewerIndex.nearby(anchor, Math.sqrt(rangeSquared))) {
            action.accept(viewer.player());
        }
        return true;
    }

    public void forEachViewerWithinBox(Location anchor, double range, Consumer<Player> action) {
        for (HologramTick.Viewer viewer : viewerIndex.withinBox(anchor, range)) {
            action.accept(viewer.player());
        }
    }

    private void captureOnlineViewers() {
        for (Player player : Bukkit.getOnlinePlayers()) {
            captureViewer(player);
        }
    }

    private void captureViewer(Player player) {
        captureViewer(player, 0L);
    }

    private void captureViewer(Player player, long delayTicks) {
        Runnable capture = () -> {
            if (player.isOnline()) {
                updateViewerLocation(player, player.getLocation());
            }
        };
        FoliaScheduler.runEntity(plugin, player, capture, delayTicks,
            () -> viewerIndex.remove(player.getUniqueId()));
    }

    private void updateViewerLocation(Player player, Location location) {
        if (viewerIndex.update(player, location)) {
            refreshPersonalizedTracking(player);
        }
    }

    private void reconcileViewers() {
        viewerIndex.reconcileBatch(VIEWER_RECONCILE_BATCH, this::captureViewer);
    }

    private void sweepLeases() {
        long now = System.nanoTime();
        if (leased.isEmpty() || now < nextLeaseSweepNanos) {
            return;
        }
        nextLeaseSweepNanos = now + LEASE_SWEEP_INTERVAL_NANOS;
        for (TextDisplay display : leased.values()) {
            Runnable inspect = () -> {
                if (!display.isValid()) {
                    forgetDisplay(display);
                }
            };
            if (!plugin.runtime().scheduler().runEntity(display, inspect)) {
                forgetDisplay(display);
            }
        }
    }

    void prunePlayer(UUID playerId) {
        ViewerWorkQueue queue = viewerWorkQueues.remove(playerId);
        if (queue != null) {
            queue.tasks.clear();
        }
        for (TemporaryHologramDisplay temporary : temporaries) {
            temporary.onPlayerQuit(playerId);
        }

        for (PersistentHologram hologram : holograms.values()) {
            hologram.onPlayerQuit(playerId);
        }
        ParticleService particleService = plugin.runtime().particles();
        if (particleService != null) {
            particleService.prune(playerId);
        }
    }

    private void pollRegistry() {
        DocumentDelta delta = registry.poll();
        if (delta.isEmpty()) {
            return;
        }

        if (registry.dispatch(delta, task -> SchedulerUtils.runGlobal(plugin, task),
            () -> applyDelta(delta))) {
            return;
        }

        Gloss.warnThrottled("hologram-hotload-scheduling",
            "Hologram hot reload could not reach the server thread; the change will be retried.");
    }

    /**
     * Spawns and despawns display entities, so it never runs on the watchdog IO thread. The poll
     * that produced the delta is pure file work; only this half needs the server context.
     */
    private void applyDelta(DocumentDelta delta) {
        for (String id : delta.loaded()) {
            GlossDocument<HologramDoc> document = registry.get(delta, id);
            if (document == null) {
                continue;
            }

            applyDocument(id, document.value());
            Gloss.info("Hotloaded hologram " + id + ".json");
        }

        for (String id : delta.removed()) {
            PersistentHologram removed = holograms.remove(id);
            if (removed == null) {
                continue;
            }

            removed.despawnAll();
            unregisterHitboxes(id);
            viewerIndex.forgetHologramPages(id);
            Gloss.info("Hologram " + id + " removed from disk.");
        }
        requestDriverIntervalReconcile();
    }

    private void loadAll() {
        registry.reload();
        for (GlossDocument<HologramDoc> document : registry.snapshot().values()) {
            applyDocument(document.id(), document.value());
        }
    }

    private void applyDocument(String id, HologramDoc doc) {
        PersistentHologram existing = holograms.get(id);
        if (existing != null) {
            existing.apply(doc);
            return;
        }

        holograms.put(id, new PersistentHologram(this, id, doc));
    }

    void sweepLoadedChunks() {
        startupChunkPurges.clear();
        for (World world : Bukkit.getWorlds()) {
            for (Chunk chunk : world.getLoadedChunks()) {
                startupChunkPurges.add(new ChunkPurge(world, chunk.getX(), chunk.getZ()));
            }
        }
        if (!startupChunkPurges.isEmpty() && startupPurgeTaskId == NO_TASK) {
            startupPurgeTaskId = plugin.runtime().scheduler().sr(this::drainStartupChunkPurges, 1);
        }
    }

    void drainStartupChunkPurges() {
        for (int scheduled = 0; scheduled < STARTUP_PURGE_BATCH; scheduled++) {
            ChunkPurge purge = startupChunkPurges.poll();
            if (purge == null) {
                stopStartupChunkPurge();
                return;
            }
            scheduleChunkPurge(purge.world(), purge.chunkX(), purge.chunkZ());
        }
        if (startupChunkPurges.isEmpty()) {
            stopStartupChunkPurge();
        }
    }

    private void stopStartupChunkPurge() {
        if (startupPurgeTaskId != NO_TASK) {
            plugin.runtime().scheduler().csr(startupPurgeTaskId);
            startupPurgeTaskId = NO_TASK;
        }
    }

    int startupChunkPurgeCount() {
        return startupChunkPurges.size();
    }

    private void scheduleChunkPurge(World world, int chunkX, int chunkZ) {
        Location anchor = new Location(world, (chunkX << 4) + 8, world.getMinHeight(), (chunkZ << 4) + 8);
        plugin.runtime().scheduler().runAt(anchor, () -> purgeChunk(world, chunkX, chunkZ), 1);
    }

    private void purgeChunk(World world, int chunkX, int chunkZ) {
        if (!world.isChunkLoaded(chunkX, chunkZ)) {
            return;
        }

        for (Entity entity : world.getChunkAt(chunkX, chunkZ).getEntities()) {
            purgeOrphan(entity);
        }
    }

    private void purgeOrphan(Entity entity) {
        if (!(entity instanceof TextDisplay display)) {
            return;
        }
        if (leased.containsKey(display.getUniqueId()) || !isGlossDisplay(display)) {
            return;
        }

        display.remove();
    }

    private boolean isGlossDisplay(TextDisplay display) {
        return display.getScoreboardTags().contains(DISPLAY_TAG)
            || display.getPersistentDataContainer().has(markerKey, PersistentDataType.BOOLEAN);
    }

    private static Thread createFileThread(Runnable task) {
        Thread thread = new Thread(task, "Gloss Hologram IO");
        thread.setDaemon(true);
        return thread;
    }

    private static Runnable once(Runnable action) {
        AtomicBoolean executed = new AtomicBoolean();
        return () -> {
            if (executed.compareAndSet(false, true)) {
                action.run();
            }
        };
    }

    private static String requireSafeId(String id) {
        Objects.requireNonNull(id, "Hologram id may not be null.");
        if (id.isBlank()) {
            throw new IllegalArgumentException("Hologram id may not be blank.");
        }
        if (id.contains("/") || id.contains("\\") || id.contains("..")) {
            throw new IllegalArgumentException("Hologram id may not contain path characters.");
        }

        return id;
    }

    static final class ViewerWorkQueue {
        private final Map<String, Runnable> tasks = new ConcurrentHashMap<>();
        private final AtomicBoolean scheduled = new AtomicBoolean();
        private final Runnable drain;

        ViewerWorkQueue(HologramService service, UUID playerId) {
            drain = () -> service.drainViewerWork(playerId, this);
        }

        void put(String key, Runnable work) {
            tasks.put(key, work);
        }

        int pendingCount() {
            return tasks.size();
        }

        Runnable remove(String key) {
            return tasks.remove(key);
        }
    }

    private final class HologramListener implements Listener {
        @EventHandler
        public void onEntitiesLoad(EntitiesLoadEvent event) {
            for (Entity entity : event.getEntities()) {
                purgeOrphan(entity);
            }
        }

        @EventHandler(priority = EventPriority.MONITOR)
        public void onPlayerQuit(PlayerQuitEvent event) {
            UUID playerId = event.getPlayer().getUniqueId();
            viewerIndex.remove(playerId);
            prunePlayer(playerId);
        }

        @EventHandler(priority = EventPriority.MONITOR)
        public void onPlayerJoin(PlayerJoinEvent event) {
            viewerIndex.update(event.getPlayer(), event.getPlayer().getLocation());
            reconcileViewerLifecycle(event.getPlayer());
        }

        @EventHandler(priority = EventPriority.MONITOR, ignoreCancelled = true)
        public void onPlayerMove(PlayerMoveEvent event) {
            if (!(event instanceof PlayerTeleportEvent) && event.getTo() != null) {
                updateViewerLocation(event.getPlayer(), event.getTo());
            }
        }

        @EventHandler(priority = EventPriority.MONITOR, ignoreCancelled = true)
        public void onPlayerTeleport(PlayerTeleportEvent event) {
            if (event.getTo() != null) {
                viewerIndex.update(event.getPlayer(), event.getTo());
                reconcileViewerLifecycle(event.getPlayer());
            }
        }

        @EventHandler(priority = EventPriority.MONITOR)
        public void onPlayerChangedWorld(PlayerChangedWorldEvent event) {
            viewerIndex.update(event.getPlayer(), event.getPlayer().getLocation());
            reconcileViewerLifecycle(event.getPlayer());
        }

        @EventHandler(priority = EventPriority.MONITOR)
        public void onPlayerRespawn(PlayerRespawnEvent event) {
            viewerIndex.update(event.getPlayer(), event.getRespawnLocation());
            reconcileViewerLifecycle(event.getPlayer());
        }

        @EventHandler(priority = EventPriority.MONITOR)
        public void onVehicleMove(VehicleMoveEvent event) {
            reconcilePassengers(event.getVehicle().getPassengers());
        }

        @EventHandler(priority = EventPriority.MONITOR, ignoreCancelled = true)
        public void onVehicleEnter(VehicleEnterEvent event) {
            if (event.getEntered() instanceof Player player) {
                captureViewer(player, 1L);
            }
        }

        @EventHandler(priority = EventPriority.MONITOR, ignoreCancelled = true)
        public void onVehicleExit(VehicleExitEvent event) {
            if (event.getExited() instanceof Player player) {
                captureViewer(player, 1L);
            }
        }
    }

    private void reconcilePassengers(List<Entity> passengers) {
        for (Entity passenger : passengers) {
            if (passenger instanceof Player player) {
                captureViewer(player, 1L);
            }
            if (!passenger.getPassengers().isEmpty()) {
                reconcilePassengers(passenger.getPassengers());
            }
        }
    }

    private void reconcileViewerLifecycle(Player player) {
        for (TemporaryHologramDisplay temporary : temporaries) {
            temporary.invalidateTrackingFor(player);
            temporary.reconcileVisibilityFor(player);
        }
        invalidatePersonalizedTracking(player, true);
    }

    private void invalidatePersonalizedTracking(Player player, boolean clearClientText) {
        for (PersistentHologram hologram : holograms.values()) {
            hologram.invalidateTrackingFor(player, clearClientText);
        }
    }

    private void refreshPersonalizedTracking(Player player) {
        for (PersistentHologram hologram : holograms.values()) {
            hologram.refreshTrackingFor(player);
        }
    }

    @Override
    public Map<String, DocumentRegistry<?>> registries() {
        return Map.of("holograms", registry);
    }
}
