package art.arcane.gloss.indicator;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.service.VisibilityGovernor;
import art.arcane.gloss.bedrock.BedrockPolicy;
import art.arcane.gloss.bedrock.BedrockSurface;
import art.arcane.gloss.GlossConfig;
import art.arcane.gloss.api.HologramPresentation;
import art.arcane.gloss.api.TemporaryHologram;
import art.arcane.gloss.condition.BoundedConditionErrorCallback;
import art.arcane.gloss.condition.GlossConditionContext;
import art.arcane.gloss.condition.GlossConditionScope;
import art.arcane.gloss.doc.DocumentDelta;
import art.arcane.gloss.doc.DocumentRegistry;
import art.arcane.gloss.doc.GlossDocument;
import art.arcane.gloss.doc.RegistryOwner;
import art.arcane.gloss.doc.ShippedDefaults;
import art.arcane.gloss.doc.ShippedDocumentCatalog;
import art.arcane.gloss.service.AdmissionBudget;
import art.arcane.gloss.service.GlossTelemetry;
import art.arcane.volmlib.util.math.M;
import art.arcane.volmlib.util.scheduling.FoliaScheduler;
import art.arcane.volmlib.util.scheduling.SchedulerUtils;
import art.arcane.volmlib.util.scheduling.SlidingWindowRateLimiter;
import org.bukkit.Location;
import org.bukkit.World;
import org.bukkit.entity.Entity;
import org.bukkit.entity.LivingEntity;
import org.bukkit.entity.Player;
import org.bukkit.event.EventHandler;
import org.bukkit.event.EventPriority;
import org.bukkit.event.HandlerList;
import org.bukkit.event.Listener;
import org.bukkit.event.entity.EntityDamageEvent;
import org.bukkit.event.entity.EntityRegainHealthEvent;
import org.bukkit.event.player.PlayerChangedWorldEvent;
import org.bukkit.event.player.PlayerJoinEvent;
import org.bukkit.event.player.PlayerMoveEvent;
import org.bukkit.event.player.PlayerRespawnEvent;
import org.bukkit.util.Vector;

import java.io.File;
import java.util.Iterator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ThreadLocalRandom;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicLong;
import java.util.function.Supplier;

public final class DamageIndicatorsService implements Listener, RegistryOwner {
    private static final int DRIVER_INTERVAL_TICKS = 2;
    private static final long BUDGET_WINDOW_MS = 1000L;

    private final Gloss plugin;
    private final ShippedDefaults defaults;
    private final DocumentRegistry<DamageIndicatorSettingsDoc> settings;
    private final Map<UUID, Long> debounce = new ConcurrentHashMap<>();
    private final IndicatorSampleWindow samples = new IndicatorSampleWindow();
    private final SlidingWindowRateLimiter rateLimiter = new SlidingWindowRateLimiter();
    private final Map<String, LiveIndicator> live = new ConcurrentHashMap<>();
    private final IndicatorChunkIndex<LiveIndicator> index = new IndicatorChunkIndex<>();
    private final AtomicLong sequence = new AtomicLong();
    private final AtomicLong lifecycleEpoch = new AtomicLong();
    private final IndicatorBudget budget = new IndicatorBudget(BUDGET_WINDOW_MS);
    private final AdmissionBudget admissions = new AdmissionBudget(Integer.MAX_VALUE);
    private final BoundedConditionErrorCallback conditionErrors = BoundedConditionErrorCallback.bounded(
        32, error -> Gloss.logExceptionStackThrottled(false,
            "damage-indicator-condition-" + error.path(), error.cause(),
            "Could not evaluate damage-indicator condition %s.", error.path()));
    private final DamageIndicatorCriticality criticality;

    private volatile ActiveSettings activeSettings = ActiveSettings.defaults();
    private int driverTaskId = -1;
    private volatile boolean started;
    private volatile boolean listening;

    public DamageIndicatorsService(Gloss plugin) {
        this.plugin = plugin;
        criticality = DamageIndicatorCriticality.load();
        if (plugin == null) {
            defaults = null;
            settings = null;
            return;
        }
        File folder = new File(plugin.getDataFolder(), DamageIndicatorSettingsDoc.KIND);
        defaults = new ShippedDefaults(DamageIndicatorSettingsDoc.KIND, folder,
            ShippedDocumentCatalog.DAMAGE_INDICATORS.names());
        settings = DocumentRegistry.folder(DamageIndicatorSettingsDoc.KIND, folder,
            DamageIndicatorSettingsDoc::parse, DamageIndicatorSettingsDoc::revision);
    }

    public void enable() {
        if (started) {
            return;
        }
        started = true;
        loadSettings();
        plugin.runtime().watchdog().register(DamageIndicatorSettingsDoc.KIND, this::pollSettings);
        applyFeatureState();
    }

    public void disable() {
        unregister();
        destroyAll();
        debounce.clear();
        if (started) {
            plugin.runtime().watchdog().unregister(DamageIndicatorSettingsDoc.KIND);
            settings.close();
            started = false;
        }
    }

    public void reload() {
        if (!started) {
            enable();
            return;
        }
        loadSettings();
        applyFeatureState();
    }

    public void reloadSettings() {
        if (started) {
            loadSettings();
        }
    }

    public List<String> resetToDefault(String nameOrStar) {
        List<String> restored = defaults.resetToDefault(nameOrStar);
        if (!restored.isEmpty()) {
            loadSettings();
        }
        return restored;
    }

    public int activeCount() {
        return admissions.active();
    }

    @EventHandler(priority = EventPriority.MONITOR, ignoreCancelled = true)
    public void onDamage(EntityDamageEvent event) {
        ActiveSettings snapshot = activeSettings;
        sample(event.getEntity(), snapshot,
            () -> DamageIndicatorEventSnapshot.damage(event, plugin, criticality));
    }

    @EventHandler(priority = EventPriority.MONITOR, ignoreCancelled = true)
    public void onRegainHealth(EntityRegainHealthEvent event) {
        ActiveSettings snapshot = activeSettings;
        sample(event.getEntity(), snapshot, () -> DamageIndicatorEventSnapshot.healing(event));
    }

    @EventHandler(priority = EventPriority.MONITOR)
    public void onViewerJoin(PlayerJoinEvent event) {
        Player viewer = event.getPlayer();
        reevaluateViewer(viewer);
    }

    @EventHandler(priority = EventPriority.MONITOR)
    public void onViewerChangedWorld(PlayerChangedWorldEvent event) {
        reevaluateViewer(event.getPlayer());
    }

    @EventHandler(priority = EventPriority.MONITOR)
    public void onViewerRespawn(PlayerRespawnEvent event) {
        reevaluateViewer(event.getPlayer());
    }

    @EventHandler(priority = EventPriority.MONITOR, ignoreCancelled = true)
    public void onViewerMove(PlayerMoveEvent event) {
        if (index.isEmpty()) {
            return;
        }
        Location destination = event.getTo();
        if (destination == null || sameChunk(event.getFrom(), destination)) {
            return;
        }
        reevaluateViewer(event.getPlayer());
    }

    private void register() {
        if (listening) {
            return;
        }
        lifecycleEpoch.incrementAndGet();
        plugin.getServer().getPluginManager().registerEvents(this, plugin);
        listening = true;
        driverTaskId = plugin.runtime().scheduler().ar(this::drive, DRIVER_INTERVAL_TICKS);
    }

    private void unregister() {
        if (!listening) {
            return;
        }
        listening = false;
        lifecycleEpoch.incrementAndGet();
        if (driverTaskId != -1) {
            plugin.runtime().scheduler().car(driverTaskId);
            driverTaskId = -1;
        }
        HandlerList.unregisterAll(this);
    }

    private void applyFeatureState() {
        if (plugin.runtime().cfg().indicators().enabled()) {
            if (!listening) {
                register();
            }
            return;
        }
        unregister();
        destroyAll();
        debounce.clear();
    }

    private void loadSettings() {
        if (plugin.runtime().cfg().indicators().enabled()) {
            defaults.extractMissing();
        }
        settings.reload();
        GlossDocument<DamageIndicatorSettingsDoc> document =
            settings.get(DamageIndicatorSettingsDoc.DEFAULT_ID);
        applySettings(document == null ? DamageIndicatorSettingsDoc.DEFAULTS : document.value());
    }

    private void pollSettings() {
        DocumentDelta delta = settings.poll();
        if (delta.isEmpty()) {
            return;
        }
        GlossDocument<DamageIndicatorSettingsDoc> document =
            settings.get(delta, DamageIndicatorSettingsDoc.DEFAULT_ID);
        DamageIndicatorSettingsDoc updated = document == null
            ? DamageIndicatorSettingsDoc.DEFAULTS
            : document.value();
        if (!settings.dispatch(delta, task -> SchedulerUtils.runGlobal(plugin, task),
            () -> applySettings(updated))) {
            Gloss.warnThrottled("damage-indicator-hotload-scheduling",
                "Could not apply hot-reloaded damage-indicator settings on the server thread; "
                    + "the change will be retried.");
        }
    }

    private void applySettings(DamageIndicatorSettingsDoc updated) {
        ActiveSettings previous = activeSettings;
        activeSettings = new ActiveSettings(updated, DamageIndicatorConditionPlan.compile(updated));
        if (listening && !previous.document().equals(updated)) {
            lifecycleEpoch.incrementAndGet();
            destroyAll();
        }
    }

    private void drive() {
        long now = nowMs();
        Iterator<Map.Entry<UUID, Long>> debounced = debounce.entrySet().iterator();
        while (debounced.hasNext()) {
            if (debounced.next().getValue() <= now) {
                debounced.remove();
            }
        }
        Iterator<Map.Entry<String, LiveIndicator>> indicators = live.entrySet().iterator();
        while (indicators.hasNext()) {
            Map.Entry<String, LiveIndicator> entry = indicators.next();
            LiveIndicator indicator = entry.getValue();
            if (indicator.expiresAtMs <= now && live.remove(entry.getKey(), indicator)) {
                indicator.retire(true);
            } else if (indicator.conditions.dynamicShow()) {
                scheduleAudience(indicator);
            }
        }
    }

    private void sample(Entity entity, ActiveSettings snapshot,
                        Supplier<DamageIndicatorEventSnapshot> eventSnapshot) {
        GlossConfig.Indicators cfg = plugin.runtime().cfg().indicators();
        if (!cfg.enabled()) {
            return;
        }
        if (!(entity instanceof LivingEntity living)) {
            return;
        }
        UUID entityId = living.getUniqueId();
        DamageIndicatorSettingsDoc.Limits limits = snapshot.document().limits();
        AdmissionBudget.Lease lease = samples.begin(entityId, limits.maxPendingSamples());
        if (lease == null) {
            return;
        }
        boolean scheduled = false;
        try {
            DamageIndicatorEventSnapshot captured = admit(entityId, limits.maxPerSecond(), nowMs(), eventSnapshot);
            if (captured == null) {
                return;
            }
            double before = living.getHealth();
            scheduled = FoliaScheduler.runEntity(plugin, living, () -> {
                if (samples.finish(entityId, lease)) {
                    compare(living, before, snapshot, captured);
                }
            }, limits.aggregationTicks(), () -> samples.finish(entityId, lease));
        } finally {
            if (!scheduled) {
                samples.finish(entityId, lease);
            }
        }
    }

    /** Builds the event snapshot only once the rate and debounce gates have admitted the event. */
    DamageIndicatorEventSnapshot admit(UUID entityId, int maxPerSecond, long nowMs,
                                       Supplier<DamageIndicatorEventSnapshot> eventSnapshot) {
        if (budget.saturated(nowMs, maxPerSecond)) {
            return null;
        }
        if (!claimDebounce(debounce, entityId, nowMs, activeSettings.document().limits().debounceMs())) {
            return null;
        }
        return eventSnapshot.get();
    }

    static boolean claimDebounce(Map<UUID, Long> debounce, UUID entityId, long nowMs, long windowMs) {
        Long existing = debounce.putIfAbsent(entityId, nowMs + windowMs);
        if (existing == null) {
            return true;
        }
        if (existing > nowMs) {
            return false;
        }
        return debounce.replace(entityId, existing, nowMs + windowMs);
    }

    private void compare(LivingEntity living, double before, ActiveSettings snapshot,
                         DamageIndicatorEventSnapshot eventSnapshot) {
        if (!listening || !plugin.runtime().cfg().indicators().enabled() || snapshot != activeSettings) {
            return;
        }
        double after = living.getHealth();
        double amount = eventSnapshot.damage() ? before - after : after - before;
        DamageIndicatorSettingsDoc document = snapshot.document();
        if (amount <= document.limits().minimumDelta()) {
            return;
        }
        Map<String, Object> values = eventSnapshot.values(living, plugin, amount);
        GlossConditionContext context = new GlossConditionContext(
            null, living, null, living.getLocation(), values);
        DamageIndicatorSettingsDoc.IndicatorPresentation presentation = snapshot.conditions().select(
            eventSnapshot.damage(), new GlossConditionScope(plugin, context), conditionErrors);
        if (presentation == null) {
            return;
        }
        int limit = document.limits().maxPerSecond();
        if (!rateLimiter.tryAcquire(limit)) {
            return;
        }
        budget.record(nowMs(), limit);
        spawn(living, amount, eventSnapshot.damage(), snapshot, presentation, values);
    }

    private void spawn(LivingEntity target, double amount, boolean damage,
                       ActiveSettings snapshot,
                       DamageIndicatorSettingsDoc.IndicatorPresentation presentation,
                       Map<String, Object> eventValues) {
        long spawnEpoch = lifecycleEpoch.get();
        if (!listening) {
            return;
        }
        DamageIndicatorSettingsDoc.Limits limits = snapshot.document().limits();
        AdmissionBudget.Lease admission = admissions.tryAcquire(
            liveLimit(limits.maxPerSecond(), limits.lifetimeMs(), plugin.runtime().cfg().indicators().maxActive()));
        if (admission == null) {
            return;
        }
        TemporaryHologram hologram = null;
        LiveIndicator candidate = null;
        String id = null;
        boolean retained = false;
        try {
            Location anchor = target.getLocation();
            Vector offset = presentation.offset();
            DamageIndicatorSettingsDoc.Motion motion = presentation.motion();
            DamageIndicatorSettingsDoc.Transform transform = presentation.transform();
            double angleRadians = ThreadLocalRandom.current().nextDouble(Math.PI * 2.0D);
            double lifetimeSeconds = limits.lifetimeMs() / 1000.0D;
            long startedNanos = System.nanoTime();
            DamageIndicatorTrajectory.Frame initialFrame = DamageIndicatorTrajectory.sample(
                offset, motion, transform, angleRadians, 0.0D, lifetimeSeconds);
            Location initial = offsetFrom(anchor, initialFrame.x(), initialFrame.y(), initialFrame.z());
            id = (damage ? "dmg-" : "heal-") + target.getUniqueId() + "-"
                + M.ms() + "-" + sequence.incrementAndGet();
            hologram = plugin.runtime().holograms().createTemporary(id, initial, limits.lifetimeMs());
        plugin.runtime().holograms().setVisibilitySurface(hologram, VisibilityGovernor.Surface.INDICATOR);
            plugin.runtime().holograms().setRefresh(hologram, presentation.refresh());
            plugin.runtime().holograms().setViewDistance(hologram, limits.viewRange());
            hologram.setStyle(presentation.style());
            hologram.setBox(presentation.box());
            hologram.setParticleLayers(presentation.particleLayers());
            String formatted = IndicatorTextFormat.format(amount, limits.decimals());
            hologram.addLine(IndicatorTextFormat.template(presentation.format(), formatted));
            plugin.runtime().holograms().setTextTransform(hologram, rendered -> IndicatorTextFormat.names(rendered, eventValues));
            hologram.viewers().whitelist();

            hologram.bindPosition(target, () -> {
                DamageIndicatorTrajectory.Frame frame = DamageIndicatorTrajectory.sample(
                    offset, motion, transform, angleRadians,
                    elapsedSeconds(startedNanos), lifetimeSeconds);
                return offsetFrom(anchor, frame.x(), frame.y(), frame.z());
            });
            hologram.bindPresentation(target, () -> {
                DamageIndicatorTrajectory.Frame frame = DamageIndicatorTrajectory.sample(
                    offset, motion, transform, angleRadians,
                    elapsedSeconds(startedNanos), lifetimeSeconds);
                return new HologramPresentation(
                    frame.scale(), frame.scale(), frame.scale(),
                    0.0D, 0.0D, frame.spinDegrees(), frame.opacity());
            });

            candidate = new LiveIndicator(
                hologram,
                nowMs() + limits.lifetimeMs(),
                admission,
                snapshot.conditions(),
                eventValues,
                anchor,
                limits.viewRange());
            live.put(id, candidate);
            candidate.index();
            if (!spawnStillCurrent(
                listening, lifecycleEpoch.get(), spawnEpoch, plugin.runtime().cfg().indicators().enabled())) {
                return;
            }
            retained = true;
            scheduleAudience(candidate);
            GlossTelemetry.countIndicatorSpawn();
        } catch (RuntimeException failure) {
            Gloss.logExceptionStackThrottled(false, "damage-indicator-create", failure,
                "Could not create a damage indicator for entity %s.", target.getUniqueId());
        } finally {
            if (!retained) {
                if (candidate != null) {
                    if (id != null) {
                        live.remove(id, candidate);
                    }
                    candidate.retire(true);
                } else {
                    destroyFailedSpawn(hologram);
                    admission.close();
                }
            }
        }
    }

    private void destroyAll() {
        samples.clear();
        int failures = 0;
        for (Map.Entry<String, LiveIndicator> entry : live.entrySet()) {
            LiveIndicator indicator = entry.getValue();
            if (live.remove(entry.getKey(), indicator) && !indicator.retire(true)) {
                failures++;
            }
        }
        index.clear();
        if (failures > 0) {
            Gloss.warn("Failed to destroy " + failures + " damage indicators on shutdown.");
        }
    }

    private void scheduleAudience(LiveIndicator indicator) {
        plugin.runtime().holograms().forEachNearbyViewer(
            indicator.anchor, indicator.rangeSquared, viewer -> {
                FoliaScheduler.runEntity(plugin, viewer, () -> {
                    if (listening && viewer.isOnline()) {
                        indicator.updateViewer(viewer);
                    }
                });
            });
    }

    /** Indicators are text displays; a Bedrock viewer renders nothing, so it never joins one. */
    private boolean hiddenOnBedrock(Player viewer) {
        BedrockPolicy policy = BedrockPolicy.of(plugin);
        return policy != null && policy.hides(BedrockSurface.INDICATOR, viewer);
    }

    private void reevaluateViewer(Player viewer) {
        if (!listening || !viewer.isOnline() || index.isEmpty()) {
            return;
        }
        Location viewerLocation = viewer.getLocation();
        World world = viewerLocation.getWorld();
        if (world == null) {
            return;
        }
        index.forEachNear(world.getUID(), viewerLocation.getBlockX() >> 4, viewerLocation.getBlockZ() >> 4,
            indicator -> indicator.updateViewer(viewer, viewerLocation));
    }

    private static boolean sameChunk(Location first, Location second) {
        return first.getWorld() == second.getWorld()
            && (first.getBlockX() >> 4) == (second.getBlockX() >> 4)
            && (first.getBlockZ() >> 4) == (second.getBlockZ() >> 4);
    }

    static int liveLimit(int maxPerSecond, long maxMsAlive, int maximum) {
        long rate = Math.max(1L, maxPerSecond);
        long lifetime = Math.max(1L, maxMsAlive);
        int limit = Math.max(1, maximum);
        if (lifetime > (limit * 1000L) / rate) {
            return limit;
        }
        long expected = (rate * lifetime + 999L) / 1000L;
        return (int) Math.min(limit, Math.max(1L, expected));
    }

    static boolean spawnStillCurrent(boolean listening, long currentEpoch, long spawnEpoch, boolean enabled) {
        return listening && enabled && currentEpoch == spawnEpoch;
    }

    static Location offsetFrom(Location origin, double x, double y, double z) {
        return origin.clone().add(x, y, z);
    }

    private static void destroyFailedSpawn(TemporaryHologram hologram) {
        if (hologram == null) {
            return;
        }
        try {
            hologram.destroy();
        } catch (Throwable failure) {
            Gloss.logExceptionStackThrottled(false, "damage-indicator-cleanup", failure,
                "Could not clean up a failed damage indicator spawn.");
        }
    }

    private static long nowMs() {
        return System.nanoTime() / 1_000_000L;
    }

    private static double elapsedSeconds(long startedNanos) {
        return Math.max(0L, System.nanoTime() - startedNanos) / 1_000_000_000.0D;
    }

    private record ActiveSettings(DamageIndicatorSettingsDoc document,
                                  DamageIndicatorConditionPlan conditions) {
        private static ActiveSettings defaults() {
            DamageIndicatorSettingsDoc document = DamageIndicatorSettingsDoc.DEFAULTS;
            return new ActiveSettings(document, DamageIndicatorConditionPlan.compile(document));
        }
    }

    private final class LiveIndicator {
        private final TemporaryHologram hologram;
        private final long expiresAtMs;
        private final AdmissionBudget.Lease admission;
        private final DamageIndicatorConditionPlan conditions;
        private final Map<String, Object> eventValues;
        private final Location anchor;
        private final double rangeSquared;
        private final UUID worldId;
        private final int chunkX;
        private final int chunkZ;
        private final int chunkRadius;
        private final AtomicBoolean retired = new AtomicBoolean();

        private LiveIndicator(TemporaryHologram hologram, long expiresAtMs,
                              AdmissionBudget.Lease admission,
                              DamageIndicatorConditionPlan conditions,
                              Map<String, Object> eventValues,
                              Location anchor,
                              double viewRange) {
            this.hologram = hologram;
            this.expiresAtMs = expiresAtMs;
            this.admission = admission;
            this.conditions = conditions;
            this.eventValues = Map.copyOf(eventValues);
            this.anchor = anchor.clone();
            this.rangeSquared = viewRange * viewRange;
            World world = this.anchor.getWorld();
            this.worldId = world == null ? null : world.getUID();
            this.chunkX = this.anchor.getBlockX() >> 4;
            this.chunkZ = this.anchor.getBlockZ() >> 4;
            this.chunkRadius = IndicatorChunkIndex.chunkRadius(viewRange);
        }

        private void index() {
            index.add(worldId, chunkX, chunkZ, chunkRadius, this);
        }

        private void updateViewer(Player viewer) {
            updateViewer(viewer, viewer.getLocation());
        }

        private void updateViewer(Player viewer, Location viewerLocation) {
            if (retired.get()) {
                return;
            }
            if (viewerLocation.getWorld() != anchor.getWorld()
                || viewerLocation.distanceSquared(anchor) > rangeSquared) {
                hologram.viewers().remove(viewer.getUniqueId());
                return;
            }
            GlossConditionContext context = new GlossConditionContext(
                viewer, null, null, viewerLocation, eventValues);
            boolean included = !hiddenOnBedrock(viewer) && conditions.includesViewer(
                new GlossConditionScope(plugin, context), conditionErrors);
            if (included) {
                hologram.viewers().add(viewer.getUniqueId());
            } else {
                hologram.viewers().remove(viewer.getUniqueId());
            }
        }

        private boolean retire(boolean destroy) {
            if (!retired.compareAndSet(false, true)) {
                return true;
            }
            index.remove(worldId, chunkX, chunkZ, this);
            try {
                if (destroy) {
                    hologram.destroy();
                }
                return true;
            } catch (Throwable failure) {
                Gloss.logExceptionStackThrottled(false, "damage-indicator-destroy", failure,
                    "Could not destroy a damage indicator.");
                return false;
            } finally {
                admission.close();
            }
        }
    }


    @Override
    public Map<String, DocumentRegistry<?>> registries() {
        return Map.of("damage-indicators", settings);
    }
}
