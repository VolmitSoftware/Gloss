package art.arcane.gloss.tab;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.behavior.ExplainReport;
import art.arcane.gloss.behavior.ExplainReports;
import art.arcane.gloss.behavior.Explainable;
import art.arcane.gloss.condition.BoundedConditionErrorCallback;
import art.arcane.gloss.condition.GlossConditionContext;
import art.arcane.gloss.condition.GlossConditionScope;
import art.arcane.gloss.condition.RoleSnapshotStore;
import art.arcane.gloss.condition.EntityRoleSnapshotRuntime;
import art.arcane.gloss.condition.RoleSnapshotScope;
import art.arcane.gloss.condition.RoleSnapshotPendingException;
import art.arcane.gloss.expr.ExprScope;
import art.arcane.gloss.expr.ExprVariableContext;
import art.arcane.gloss.doc.DocumentDelta;
import art.arcane.gloss.doc.DocumentRegistry;
import art.arcane.gloss.doc.GlossDocument;
import art.arcane.gloss.doc.RegistryOwner;
import art.arcane.gloss.doc.ShippedDefaults;
import art.arcane.gloss.doc.ShippedDocumentCatalog;
import art.arcane.gloss.text.TextPipeline;
import art.arcane.volmlib.util.scheduling.FoliaScheduler;
import art.arcane.volmlib.util.scheduling.SchedulerUtils;
import com.github.retrooper.packetevents.PacketEvents;
import com.github.retrooper.packetevents.event.PacketListenerCommon;
import org.bukkit.Bukkit;
import org.bukkit.entity.Player;
import org.bukkit.entity.Entity;
import com.github.retrooper.packetevents.protocol.player.TextureProperty;
import com.github.retrooper.packetevents.protocol.player.User;
import com.github.retrooper.packetevents.protocol.player.ClientVersion;
import org.bukkit.event.EventHandler;
import org.bukkit.event.EventPriority;
import org.bukkit.event.HandlerList;
import org.bukkit.event.Listener;
import org.bukkit.event.player.PlayerChangedWorldEvent;
import org.bukkit.event.player.PlayerJoinEvent;
import org.bukkit.event.player.PlayerQuitEvent;
import org.bukkit.event.player.PlayerRespawnEvent;

import java.io.File;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicLong;
import java.util.concurrent.atomic.AtomicReference;
import java.util.function.UnaryOperator;
import java.util.function.IntConsumer;
import java.util.function.IntSupplier;

public final class TablistService implements Listener, Explainable, RegistryOwner {
    private static final String PLAYER_TOKEN = "$player";
    static final String GROUP_TOKEN = "$group";
    private static final int ANIMATION_REFRESH_INTERVAL_TICKS = 1;
    private static final int DRIVER_STRIPE_PERIOD_TICKS = 1;
    private static final int VIEWER_DEPENDENT = TextPipeline.HAS_PLACEHOLDER | TextPipeline.HAS_FUNCTION;
    private static final long HEADER_FOOTER_HEARTBEAT_NANOS = TimeUnit.SECONDS.toNanos(30L);
    private static final int HEADER_FOOTER_HEARTBEAT_LIMIT_PER_CYCLE = 64;
    static final int APPLY_FAST = 1;
    static final int APPLY_FULL = 2;

    private final Gloss plugin;
    private final ShippedDefaults defaults;
    private final DocumentRegistry<TablistDoc> registry;
    private final Map<UUID, TabOverride> overrides;
    private final Map<UUID, String> appliedListNames;
    private final Map<UUID, AppliedHeaderFooter> appliedHeaderFooters;
    private final Map<UUID, ListNameSource> listNameSources;
    private final Map<UUID, PlayerApplyQueue> playerApplyQueues;
    private final Map<String, HeaderFooterMemo> headerFooterMemos;
    private final Set<UUID> fastOverridePlayers;
    private final Set<UUID> fastNamePlayers;
    private final Set<UUID> fastPlayers;
    private final Set<UUID> proxyPlayers;
    private final FastDriverLifecycle fastDriverLifecycle;
    private final AtomicLong docGeneration;
    private final AtomicLong driverEpoch;
    private final List<UUID> applyOrder;
    private int applyStripeIndex;
    private int applyCursor;
    private HeaderFooterHeartbeatCycle heartbeatCycle;
    private final BoundedConditionErrorCallback conditionErrors;
    private final TablistSortService sorts;
    private final TablistLayoutService layouts;
    private final RoleSnapshotStore snapshots;
    private final AtomicReference<RosterPass> pendingRoster = new AtomicReference<>();
    private volatile Map<UUID, CapturedSubject> roster = Map.of();
    private volatile Map<String, TablistLayoutDefinition.Skin> rosterTextures = Map.of();
    private volatile TablistLayoutRuntime activeLayout;
    private volatile PacketListenerCommon layoutListener;
    private volatile TablistDoc activeDoc;
    private volatile TablistRuntime activeRuntime;
    private volatile int driverTaskId;
    private volatile int driverIntervalTicks;
    private volatile boolean running;

    public TablistService(Gloss plugin) {
        this.plugin = plugin;
        this.defaults = new ShippedDefaults(TablistDoc.KIND, plugin.getDataFolder(),
            ShippedDocumentCatalog.TABLIST.names());
        this.registry = DocumentRegistry.singleFile(TablistDoc.KIND,
            new File(plugin.getDataFolder(), TablistDoc.KIND + ".json"), TablistDoc::parse, TablistDoc::revision);
        this.overrides = new ConcurrentHashMap<>();
        this.appliedListNames = new ConcurrentHashMap<>();
        this.appliedHeaderFooters = new ConcurrentHashMap<>();
        this.listNameSources = new ConcurrentHashMap<>();
        this.playerApplyQueues = new ConcurrentHashMap<>();
        this.headerFooterMemos = new ConcurrentHashMap<>();
        this.fastOverridePlayers = ConcurrentHashMap.newKeySet();
        this.fastNamePlayers = ConcurrentHashMap.newKeySet();
        this.fastPlayers = ConcurrentHashMap.newKeySet();
        this.proxyPlayers = ConcurrentHashMap.newKeySet();
        this.fastDriverLifecycle = new FastDriverLifecycle();
        this.docGeneration = new AtomicLong();
        this.driverEpoch = new AtomicLong();
        this.applyOrder = new ArrayList<>();
        this.applyStripeIndex = 0;
        this.applyCursor = 0;
        this.conditionErrors = BoundedConditionErrorCallback.bounded(100, error ->
            Gloss.logExceptionStackThrottled(false, "tablist-condition-" + error.path(), error.cause(),
                "Tablist condition %s failed and was treated as false.", error.path()));
        this.sorts = new TablistSortService(this::sendSortOrders);
        this.snapshots = new RoleSnapshotStore(new EntityRoleSnapshotRuntime(plugin, () -> running), () -> plugin.runtime().cfg().tablist().snapshotReadLimit());
        this.layouts = new TablistLayoutService(new PacketLayoutSink(),
            new TablistLayoutService.Renderers((viewer, raw) -> plugin.runtime().text().render(viewer, raw),
                this::renderLayoutName, this::layoutPlayerOrder, this::layoutSubject, name -> rosterTextures.get(name)));
        this.activeDoc = TablistDoc.DEFAULTS;
        this.activeRuntime = TablistRuntime.compile(activeDoc);
        this.activeLayout = TablistLayoutRuntime.compile(activeDoc.layout());
        this.driverTaskId = -1;
        this.driverIntervalTicks = -1;
    }

    /** Single-pass splice of the {@code $player} and {@code $group} tokens; substituted text is never rescanned. */
    /** {@code /gloss explain tablist}: the document gate plus the header/footer and list-name variants. */
    @Override
    public ExplainReport explain(String id, Player viewer) {
        return ExplainReports.tablist(doc(), GlossConditionScope.viewer(plugin, viewer));
    }

    public Map<String, Object> cadenceSnapshot() {
        synchronized (fastDriverLifecycle) {
            return Map.of(
                "configuredIntervalTicks", plugin.runtime().cfg().tablist().updateIntervalTicks(),
                "ordinaryDriverRunning", driverTaskId != -1,
                "ordinaryDriverIntervalTicks", driverTaskId == -1 ? 0 : driverIntervalTicks,
                "fastDriverRunning", fastDriverLifecycle.taskId() != -1,
                "fastDriverIntervalTicks", fastDriverLifecycle.taskId() == -1 ? 0 : ANIMATION_REFRESH_INTERVAL_TICKS);
        }
    }

    public static String substituteTokens(String raw, String playerName, String groupName) {
        if (raw == null) {
            return "";
        }
        int cursor = raw.indexOf('$');
        if (cursor < 0) {
            return raw;
        }

        String player = playerName == null ? "" : playerName;
        String group = groupName == null ? "" : groupName;
        StringBuilder out = new StringBuilder(raw.length() + 16);
        int copied = 0;
        while (cursor >= 0) {
            if (raw.startsWith(PLAYER_TOKEN, cursor)) {
                out.append(raw, copied, cursor).append(player);
                copied = cursor + PLAYER_TOKEN.length();
            } else if (raw.startsWith(GROUP_TOKEN, cursor)) {
                out.append(raw, copied, cursor).append(group);
                copied = cursor + GROUP_TOKEN.length();
            }
            cursor = raw.indexOf('$', Math.max(copied, cursor + 1));
        }
        out.append(raw, copied, raw.length());
        return out.toString();
    }

    /**
     * The shipped {@code tablist.json} is written only while the feature is on; with tablist off
     * {@link #doc()} runs on {@link TablistDoc#DEFAULTS} and nothing is materialised.
     */
    public void enable() {
        if (plugin.runtime().cfg().tablist().enabled()) {
            defaults.extractMissing();
        }
        registry.reload();
        activeDoc = committedDoc();
        activeRuntime = TablistRuntime.compile(activeDoc);
        headerFooterMemos.clear();
        docGeneration.incrementAndGet();
        activeLayout = TablistLayoutRuntime.compile(activeDoc.layout());
        Bukkit.getPluginManager().registerEvents(this, plugin);
        plugin.runtime().watchdog().register(TablistDoc.KIND, this::pollRegistry);
        syncLayoutListener();
        startDriver();
    }

    public void disable() {
        plugin.runtime().watchdog().unregister(TablistDoc.KIND);
        registry.close();
        HandlerList.unregisterAll(this);
        synchronized (fastDriverLifecycle) {
            stopDriverLocked();
            overrides.clear();
            fastOverridePlayers.clear();
            fastNamePlayers.clear();
            fastPlayers.clear();
        }
        for (PlayerApplyQueue queue : playerApplyQueues.values()) {
            queue.retire();
        }
        playerApplyQueues.clear();
        sorts.clear();
        snapshots.clear();
        roster = Map.of();
        rosterTextures = Map.of();
        restoreLayouts();
        if (layoutListener != null) {
            PacketEvents.getAPI().getEventManager().unregisterListener(layoutListener);
            layoutListener = null;
        }
        resetAppliedHeaderFooters();
        resetAppliedListNames();
    }

    public void reload() {
        stopDriver();
        if (plugin.runtime().cfg().tablist().enabled()) {
            defaults.extractMissing();
        }
        registry.reload();
        activeDoc = committedDoc();
        activeRuntime = TablistRuntime.compile(activeDoc);
        adoptLayout(activeDoc);
        headerFooterMemos.clear();
        docGeneration.incrementAndGet();
        clearFastNamePlayers();
        startDriver();
        if (!plugin.runtime().cfg().tablist().enabled()) {
            resetAppliedHeaderFooters();
            resetAppliedListNames();
        } else {
            TablistDoc doc = doc();
            if (!doc.headerFooter().enabled()) {
                resetAppliedHeaderFooters();
            }
            if (!doc.listNames().enabled()) {
                resetAppliedListNames();
            }
        }
    }

    public List<String> resetToDefault(String nameOrStar) {
        return defaults.resetToDefault(nameOrStar);
    }

    /** Players Gloss currently manages: an applied list name, header/footer, or plugin override. */
    public int managedPlayerCount() {
        if (overrides.isEmpty()) {
            if (appliedHeaderFooters.isEmpty()) {
                return appliedListNames.size();
            }
            if (appliedListNames.isEmpty()) {
                return appliedHeaderFooters.size();
            }
        }
        Set<UUID> managed = new HashSet<>(appliedListNames.keySet());
        managed.addAll(appliedHeaderFooters.keySet());
        managed.addAll(overrides.keySet());
        return managed.size();
    }

    public void setTab(Player player, String header, String footer) {
        UUID uuid = player.getUniqueId();
        TabOverride override = new TabOverride(header == null ? "" : header, footer == null ? "" : footer);
        synchronized (fastDriverLifecycle) {
            overrides.put(uuid, override);
            if (requiresFastRefresh(override)) {
                fastOverridePlayers.add(uuid);
            } else {
                fastOverridePlayers.remove(uuid);
            }
            refreshFastPlayerLocked(uuid);
            reconcileFastDriverLocked();
        }
        pushNow(player);
    }

    public void refreshProxyOwnership(Player player) {
        Runnable refresh = () -> {
            if (!player.isOnline() || suppressForProxy(player)) {
                return;
            }
            invalidateAndPush(player);
        };
        if (FoliaScheduler.isOwnedByCurrentRegion(player)) {
            refresh.run();
        } else {
            plugin.runtime().scheduler().runEntity(player, refresh);
        }
    }

    public void resetTab(Player player) {
        UUID uuid = player.getUniqueId();
        synchronized (fastDriverLifecycle) {
            overrides.remove(uuid);
            fastOverridePlayers.remove(uuid);
            refreshFastPlayerLocked(uuid);
            reconcileFastDriverLocked();
        }
        pushNow(player);
    }

    @EventHandler(priority = EventPriority.MONITOR)
    public void on(PlayerQuitEvent event) {
        UUID uuid = event.getPlayer().getUniqueId();
        snapshots.forget(uuid);
        synchronized (fastDriverLifecycle) {
            overrides.remove(uuid);
            fastOverridePlayers.remove(uuid);
            fastNamePlayers.remove(uuid);
            fastPlayers.remove(uuid);
            reconcileFastDriverLocked();
        }
        proxyPlayers.remove(uuid);
        sorts.forget(uuid);
        layouts.forget(uuid);
        appliedListNames.remove(uuid);
        appliedHeaderFooters.remove(uuid);
        listNameSources.remove(uuid);
        PlayerApplyQueue queue = playerApplyQueues.remove(uuid);
        if (queue != null) {
            queue.retire();
        }
    }

    @EventHandler(priority = EventPriority.MONITOR)
    public void on(PlayerJoinEvent event) {
        invalidateAndPush(event.getPlayer());
    }

    @EventHandler(priority = EventPriority.MONITOR)
    public void on(PlayerRespawnEvent event) {
        invalidateAndPush(event.getPlayer());
    }

    @EventHandler(priority = EventPriority.MONITOR)
    public void on(PlayerChangedWorldEvent event) {
        snapshots.forget(event.getPlayer().getUniqueId());
        invalidateAndPush(event.getPlayer());
    }

    private void rosterPass() {
        if (activeLayout == null && activeRuntime.sortWeight() == null) {
            return;
        }
        RosterPass pass = new RosterPass(new ArrayList<>(Bukkit.getOnlinePlayers()));
        if (!pass.players.isEmpty() && pendingRoster.compareAndSet(null, pass)) {
            pass.capture();
        }
    }

    /**
     * Swaps the compiled grid and matches the packet rewriter to it. Every path that changes the
     * document goes through here: a hot reload that only reassigned the runtime kept drawing the
     * grid the previous compile produced.
     */
    private void adoptLayout(TablistDoc updated) {
        snapshots.clear();
        pendingRoster.set(null);
        restoreLayouts();
        activeLayout = TablistLayoutRuntime.compile(updated.layout());
        syncLayoutListener();
    }

    /** The rewriter is only installed while a layout is live; a document may gain or lose one. */
    private void syncLayoutListener() {
        boolean wanted = activeLayout != null;
        if (wanted == (layoutListener != null)) {
            return;
        }
        if (PacketEvents.getAPI() == null || PacketEvents.getAPI().getEventManager() == null) {
            return;
        }
        if (wanted) {
            layoutListener = PacketEvents.getAPI().getEventManager()
                .registerListener(new PlayerInfoRewriteListener(new PlayerInfoRewriteListener.Ownership(
                    uuid -> !proxyOwnsTablist(uuid) && layouts.hasLayout(uuid),
                    uuid -> Bukkit.getPlayer(uuid) != null, layouts::recordUnlisted)));
            return;
        }
        PacketEvents.getAPI().getEventManager().unregisterListener(layoutListener);
        layoutListener = null;
    }

    private void restoreLayouts() {
        for (Player viewer : Bukkit.getOnlinePlayers()) {
            plugin.runtime().scheduler().runEntity(viewer, () -> layouts.restore(viewer));
        }
    }

    private void sendSortOrders(List<Player> viewers, Map<UUID, Integer> orders) {
        if (!FoliaScheduler.isFolia(plugin.getServer()) && FoliaScheduler.isPrimaryThread()) {
            List<Player> localViewers = new ArrayList<>(viewers);
            localViewers.removeIf(viewer -> !viewer.isOnline() || proxyOwnsTablist(viewer.getUniqueId()));
            TablistSortService.sendListOrder(localViewers, orders);
            return;
        }
        for (Player viewer : viewers) {
            plugin.runtime().scheduler().runEntity(viewer, () -> {
                if (viewer.isOnline() && !suppressForProxy(viewer)) {
                    TablistSortService.sendListOrder(List.of(viewer), orders);
                }
            });
        }
    }

    private int layoutPlayerOrder(Player viewer, Player subject) {
        TablistRuntime runtime = activeRuntime;
        return runtime.sortWeight() == null ? 0
            : sorts.publishedOrder(viewer.getUniqueId(), subject.getUniqueId(), runtime.sortViewerDependent());
    }

    private ExprScope sortScope(Player viewer, Player subject) {
        if (viewer == subject) {
            return new GlossConditionScope(plugin, GlossConditionContext.subject(viewer, subject, null, Map.of()));
        }
        return new RoleSnapshotScope(GlossConditionScope.viewer(plugin, viewer),
            new ExprVariableContext(viewer, subject, null, null, Map.of("subject", snapshots.view(subject))));
    }

    private TablistLayoutService.Subject layoutSubject(Player viewer, Player subject) {
        CapturedSubject captured = roster.get(subject.getUniqueId());
        return captured == null || Bukkit.getPlayer(subject.getUniqueId()) != subject
            ? null : new TablistLayoutService.Subject(captured.name(), captured.ping(),
            viewer.canSee(subject)
                && !layouts.externallyHidden(viewer.getUniqueId(), subject.getUniqueId()), captured.npc());
    }

    private String renderLayoutName(Player viewer, Player subject, String format) {
        ExprScope scope = sortScope(viewer, subject);
        TablistRuntime.ListNameProfile profile = activeRuntime.listName(scope, conditionErrors);
        CapturedSubject captured = roster.get(subject.getUniqueId());
        if (profile == null && format == null) {
            return captured == null ? "" : captured.name();
        }
        String selected = format == null ? profile.presentation().format() : format;
        Object group = selected.contains(GROUP_TOKEN) ? scope.variable("subject.group") : null;
        String raw = substituteTokens(selected, plugin.runtime().text().playerName(viewer, subject), group == null ? null : group.toString());
        return plugin.runtime().text().renderScoped(viewer, raw, scope, UnaryOperator.identity());
    }

    private TablistDoc doc() {
        return activeDoc;
    }

    private TablistDoc committedDoc() {
        GlossDocument<TablistDoc> document = registry.get(TablistDoc.KIND);
        return document == null ? TablistDoc.DEFAULTS : document.value();
    }

    private void pollRegistry() {
        DocumentDelta delta = registry.poll();
        if (delta.isEmpty()) {
            return;
        }
        if (!registry.dispatch(delta, task -> SchedulerUtils.runGlobal(plugin, task),
            () -> applyDelta(delta))) {
            Gloss.warnThrottled("tablist-hotload-scheduling",
                "Tablist hot reload could not reach the server thread; the change will be retried.");
        }
    }

    private void applyDelta(DocumentDelta delta) {
        GlossDocument<TablistDoc> document = registry.get(delta, TablistDoc.KIND);
        TablistDoc updated = document == null ? TablistDoc.DEFAULTS : document.value();
        activeDoc = updated;
        activeRuntime = TablistRuntime.compile(updated);
        adoptLayout(updated);
        headerFooterMemos.clear();
        docGeneration.incrementAndGet();
        clearFastNamePlayers();
        reconcileDriverInterval();
        if (updated.headerFooter().enabled()) {
            appliedHeaderFooters.clear();
        } else {
            resetAppliedHeaderFooters();
        }
        if (updated.listNames().enabled()) {
            appliedListNames.clear();
            listNameSources.clear();
        } else {
            resetAppliedListNames();
        }
    }

    private void startDriver() {
        synchronized (fastDriverLifecycle) {
            startDriverLocked();
        }
    }

    private void startDriverLocked() {
        if (!plugin.runtime().cfg().tablist().enabled()) {
            return;
        }
        if (driverTaskId != -1) {
            reconcileFastDriverLocked();
            return;
        }
        driverEpoch.incrementAndGet();
        pendingRoster.set(null);
        running = true;
        int intervalTicks = desiredDriverIntervalTicks();
        // The driver ticks every tick and applies a slice of the fleet, so the configured interval
        // is the per-player refresh rate rather than a single-tick burst across every player.
        driverTaskId = plugin.runtime().scheduler().sr(this::tick, DRIVER_STRIPE_PERIOD_TICKS);
        driverIntervalTicks = intervalTicks;
        applyStripeIndex = 0;
        reconcileFastDriverLocked();
    }

    private void stopDriver() {
        synchronized (fastDriverLifecycle) {
            stopDriverLocked();
        }
    }

    private void stopDriverLocked() {
        running = false;
        driverEpoch.incrementAndGet();
        pendingRoster.set(null);
        if (driverTaskId != -1) {
            plugin.runtime().scheduler().csr(driverTaskId);
            driverTaskId = -1;
        }
        fastDriverLifecycle.stop(plugin.runtime().scheduler()::csr);
        driverIntervalTicks = -1;
    }

    private void reconcileDriverInterval() {
        synchronized (fastDriverLifecycle) {
            if (!plugin.runtime().cfg().tablist().enabled()) {
                return;
            }
            int intervalTicks = desiredDriverIntervalTicks();
            if (driverTaskId != -1 && driverIntervalTicks == intervalTicks) {
                reconcileFastDriverLocked();
                return;
            }
            stopDriverLocked();
            startDriverLocked();
        }
    }

    private int desiredDriverIntervalTicks() {
        int configuredIntervalTicks = plugin.runtime().cfg().tablist().updateIntervalTicks();
        if (!plugin.runtime().cfg().text().functions()) {
            return configuredIntervalTicks;
        }
        return refreshIntervalTicks(doc(), configuredIntervalTicks);
    }

    private void reconcileFastDriver() {
        synchronized (fastDriverLifecycle) {
            reconcileFastDriverLocked();
        }
    }

    private void reconcileFastDriverLocked() {
        boolean required = running && fastDriverRequired(doc(), plugin.runtime().cfg().text().functions(),
            !fastOverridePlayers.isEmpty(), !fastNamePlayers.isEmpty(), driverIntervalTicks);
        fastDriverLifecycle.reconcile(required,
            () -> plugin.runtime().scheduler().sr(this::tickFastPlayers, ANIMATION_REFRESH_INTERVAL_TICKS),
            plugin.runtime().scheduler()::csr);
    }

    private void tick() {
        long epoch = driverEpoch.get();
        if (!isActiveEpoch(epoch)) {
            return;
        }
        int intervalTicks = Math.max(1, driverIntervalTicks);
        if (sweepsWholeFleet(intervalTicks)) {
            applyStripeIndex = 0;
            applyOrder.clear();
            applyCursor = 0;
            HeaderFooterHeartbeatCycle cycle = new HeaderFooterHeartbeatCycle(HEADER_FOOTER_HEARTBEAT_LIMIT_PER_CYCLE);
            rosterPass();
            for (Player player : Bukkit.getOnlinePlayers()) {
                requestApply(player, epoch, APPLY_FULL, cycle);
            }
            return;
        }
        if (applyStripeIndex >= intervalTicks) {
            applyStripeIndex = 0;
        }
        if (applyStripeIndex == 0) {
            beginApplyCycle();
            rosterPass();
        }
        int remaining = applyOrder.size() - applyCursor;
        if (remaining > 0) {
            int slice = stripeSize(remaining, intervalTicks - applyStripeIndex);
            for (int index = 0; index < slice; index++) {
                Player player = Bukkit.getPlayer(applyOrder.get(applyCursor++));
                if (player != null) {
                    requestApply(player, epoch, APPLY_FULL, heartbeatCycle);
                }
            }
        }
        applyStripeIndex++;
    }

    /**
     * The heartbeat budget belongs to the whole cycle, not to one tick, so the anti-entropy re-send
     * limit still means "at most this many players per interval".
     */
    private void beginApplyCycle() {
        applyOrder.clear();
        for (Player player : Bukkit.getOnlinePlayers()) {
            applyOrder.add(player.getUniqueId());
        }
        applyOrder.sort(Comparator.naturalOrder());
        applyCursor = 0;
        heartbeatCycle = new HeaderFooterHeartbeatCycle(HEADER_FOOTER_HEARTBEAT_LIMIT_PER_CYCLE);
    }

    /**
     * At a one-tick interval every tick is a whole cycle, so the roster snapshot, its sort and the
     * per-uuid player lookups are pure waste: sweep the online roster directly.
     */
    static boolean sweepsWholeFleet(int intervalTicks) {
        return intervalTicks <= 1;
    }

    /** Boards and tablist both walk their fleet this way: ceil(remaining / remaining stripes). */
    static int stripeSize(int remaining, int remainingStripes) {
        if (remaining <= 0) {
            return 0;
        }
        int stripes = Math.max(1, remainingStripes);
        return (remaining + stripes - 1) / stripes;
    }

    private void tickFastPlayers() {
        long epoch = driverEpoch.get();
        if (!isActiveEpoch(epoch)) {
            return;
        }
        for (UUID uuid : fastPlayers) {
            Player player = Bukkit.getPlayer(uuid);
            if (player == null) {
                synchronized (fastDriverLifecycle) {
                    fastOverridePlayers.remove(uuid);
                    fastNamePlayers.remove(uuid);
                    fastPlayers.remove(uuid);
                }
                continue;
            }
            requestApply(player, epoch, APPLY_FAST, null);
        }
        if (fastPlayers.isEmpty()) {
            reconcileFastDriver();
        }
    }

    private void pushNow(Player player) {
        long epoch = driverEpoch.get();
        if (!isActiveEpoch(epoch)) {
            return;
        }
        requestApply(player, epoch, APPLY_FULL, null);
    }

    private void requestApply(Player player, long epoch, int mode,
                              HeaderFooterHeartbeatCycle heartbeatCycle) {
        UUID uuid = player.getUniqueId();
        ApplyRequest request = new ApplyRequest(player, epoch, mode, heartbeatCycle);
        PlayerApplyQueue queue;
        while (true) {
            queue = playerApplyQueues.computeIfAbsent(uuid, ignored -> new PlayerApplyQueue());
            if (queue.offer(request)) {
                break;
            }
            if (!queue.isRetired()) {
                return;
            }
            playerApplyQueues.remove(uuid, queue);
        }
        PlayerApplyQueue scheduledQueue = queue;
        Runnable drain = () -> drainPlayerApplyQueue(uuid, scheduledQueue);
        AtomicBoolean retired = new AtomicBoolean();
        Runnable retirement = () -> {
            if (!retired.compareAndSet(false, true)) {
                return;
            }
            scheduledQueue.retire();
            playerApplyQueues.remove(uuid, scheduledQueue);
        };
        if (!FoliaScheduler.runEntity(plugin, player, drain, 0L, retirement)) {
            retirement.run();
        }
    }

    private void drainPlayerApplyQueue(UUID uuid, PlayerApplyQueue queue) {
        ApplyRequest request;
        while ((request = queue.next()) != null) {
            try {
                if (!isActiveEpoch(request.epoch())) {
                    continue;
                }
                if (request.mode() == APPLY_FULL) {
                    apply(request.player(), request.heartbeatCycle());
                } else {
                    applyFastPlayer(request.player());
                }
            } catch (Throwable failure) {
                Gloss.logExceptionStackThrottled(false, "tablist-player-refresh", failure,
                    "Tablist refresh failed for %s.", uuid);
            }
        }
    }

    private boolean isActiveEpoch(long epoch) {
        return running && epoch == driverEpoch.get() && plugin.runtime().cfg().tablist().enabled();
    }

    private void apply(Player player, HeaderFooterHeartbeatCycle heartbeatCycle) {
        if (!player.isOnline() || suppressForProxy(player)) {
            return;
        }
        TablistDoc doc = doc();
        if (doc.headerFooter().enabled()) {
            applyHeaderFooter(player, heartbeatCycle);
        }
        applyListName(player, doc);
    }

    private void applyHeaderFooter(Player player, HeaderFooterHeartbeatCycle heartbeatCycle) {
        GlossConditionScope scope = GlossConditionScope.viewer(plugin, player);
        TablistRuntime runtime = activeRuntime;
        TabOverride override = overrides.get(player.getUniqueId());
        String header = "";
        String footer = "";
        if (override != null) {
            if (runtime.headerFooterVisible(scope, conditionErrors)) {
                header = renderSafe(player, override.header());
                footer = renderSafe(player, override.footer());
            }
        } else {
            TablistRuntime.HeaderFooterProfile profile = runtime.headerFooter(scope, conditionErrors);
            if (profile != null) {
                TablistDoc.HeaderFooterPresentation presentation = profile.presentation();
                HeaderFooterMemo memo = headerFooterMemo(profile);
                header = memo.header() == null ? renderSafe(player, presentation.header()) : memo.header();
                footer = memo.footer() == null ? renderSafe(player, presentation.footer()) : memo.footer();
            }
        }
        HeaderFooter rendered = new HeaderFooter(header, footer);
        UUID uuid = player.getUniqueId();
        AppliedHeaderFooter previous = appliedHeaderFooters.get(uuid);
        long nowNanos = System.nanoTime();
        if (shouldSendHeaderFooter(rendered, previous, nowNanos, heartbeatCycle)) {
            long nextHeartbeatNanos = nowNanos + HEADER_FOOTER_HEARTBEAT_NANOS;
            if (previous == null) {
                nextHeartbeatNanos += initialHeartbeatOffsetNanos(uuid);
            }
            appliedHeaderFooters.put(uuid, new AppliedHeaderFooter(rendered, nextHeartbeatNanos));
            player.setPlayerListHeaderFooter(header, footer);
        }
    }

    private void applyFastOverride(Player player) {
        if (!player.isOnline() || !doc().headerFooter().enabled()) {
            return;
        }
        TabOverride override = overrides.get(player.getUniqueId());
        if (override == null || !requiresFastRefresh(override)) {
            return;
        }
        applyHeaderFooter(player, null);
    }

    private void applyFastPlayer(Player player) {
        if (!player.isOnline() || suppressForProxy(player)) {
            return;
        }
        UUID uuid = player.getUniqueId();
        TablistDoc doc = doc();
        if (doc.headerFooter().enabled() && fastOverridePlayers.contains(uuid)) {
            applyFastOverride(player);
        }
        if (doc.listNames().enabled() && fastNamePlayers.contains(uuid)) {
            applyListName(player, doc);
        }
    }

    private void applyListName(Player player, TablistDoc doc) {
        UUID uuid = player.getUniqueId();
        if (!doc.listNames().enabled()) {
            setFastNamePlayer(uuid, false);
            listNameSources.remove(uuid);
            if (appliedListNames.remove(uuid) != null) {
                player.setPlayerListName(null);
            }
            return;
        }
        GlossConditionScope scope = GlossConditionScope.viewer(plugin, player);
        TablistRuntime.ListNameProfile profile = activeRuntime.listName(scope, conditionErrors);
        if (profile == null) {
            setFastNamePlayer(uuid, false);
            listNameSources.remove(uuid);
            appliedListNames.remove(uuid);
            if (!player.getName().equals(player.getPlayerListName())) {
                player.setPlayerListName(null);
            }
            return;
        }
        String template = profile.presentation().format();
        if (template.isBlank()) {
            setFastNamePlayer(uuid, false);
            listNameSources.remove(uuid);
            if (appliedListNames.remove(uuid) != null) {
                player.setPlayerListName(null);
            }
            return;
        }
        // Resolving the Vault primary group is a blocking call on a cache miss; only the formats
        // that actually splice $group pay for it.
        String primaryGroup = profile.usesGroup() ? plugin.runtime().groups().primaryGroupFor(player).orElse(null) : null;
        String substituted = substituteTokens(template, plugin.runtime().text().playerName(player, player), primaryGroup);
        setFastNamePlayer(uuid, plugin.runtime().cfg().text().functions() && profile.fastRefresh());
        if ((TextPipeline.classify(substituted) & VIEWER_DEPENDENT) == 0) {
            // Viewer-independent: the render is a pure function of the substituted text plus the
            // emoji table, so an unchanged source guarantees an unchanged applied name.
            ListNameSource source = new ListNameSource(substituted, docGeneration.get(),
                TextPipeline.emojiGeneration());
            String applied = appliedListNames.get(uuid);
            if (source.equals(listNameSources.get(uuid)) && applied != null
                && !listNameNeedsApply(applied, applied, player.getPlayerListName())) {
                return;
            }
            listNameSources.put(uuid, source);
        } else {
            listNameSources.remove(uuid);
        }
        String rendered = renderSafe(player, substituted);
        String previous = appliedListNames.get(uuid);
        if (!listNameNeedsApply(rendered, previous, player.getPlayerListName())) {
            return;
        }
        appliedListNames.put(uuid, rendered);
        player.setPlayerListName(rendered);
    }

    /**
     * Document header/footer rendered once per document revision. A template carrying a placeholder
     * or a text function stays per-viewer and is reported as {@code null} here.
     */
    private HeaderFooterMemo headerFooterMemo(TablistRuntime.HeaderFooterProfile profile) {
        long generation = docGeneration.get();
        long emojiGeneration = TextPipeline.emojiGeneration();
        HeaderFooterMemo current = headerFooterMemos.get(profile.id());
        if (current != null && current.docGeneration() == generation && current.emojiGeneration() == emojiGeneration) {
            return current;
        }
        HeaderFooterMemo built = new HeaderFooterMemo(generation, emojiGeneration,
            staticRender(profile.presentation().header()), staticRender(profile.presentation().footer()));
        headerFooterMemos.put(profile.id(), built);
        return built;
    }

    private String staticRender(String raw) {
        String value = raw == null ? "" : raw;
        return (TextPipeline.classify(value) & VIEWER_DEPENDENT) == 0 ? renderSafe(null, value) : null;
    }

    private String renderSafe(Player player, String raw) {
        String rendered = plugin.runtime().text().render(player, raw == null ? "" : raw);
        return rendered == null ? "" : rendered;
    }

    private void resetAppliedHeaderFooters() {
        for (UUID uuid : appliedHeaderFooters.keySet()) {
            Player player = Bukkit.getPlayer(uuid);
            if (player == null) {
                continue;
            }
            mutateOnEntityThread(player, () -> {
                if (!proxyOwnsTablist(uuid)) {
                    player.setPlayerListHeaderFooter("", "");
                }
            });
        }
        appliedHeaderFooters.clear();
    }

    private void resetAppliedListNames() {
        for (UUID uuid : appliedListNames.keySet()) {
            Player player = Bukkit.getPlayer(uuid);
            if (player == null) {
                continue;
            }
            mutateOnEntityThread(player, () -> {
                if (!proxyOwnsTablist(uuid)) {
                    player.setPlayerListName(null);
                }
            });
        }
        appliedListNames.clear();
        listNameSources.clear();
    }

    private void mutateOnEntityThread(Player player, Runnable action) {
        long epoch = driverEpoch.get();
        Runnable guardedAction = () -> {
            if (epoch == driverEpoch.get()) {
                action.run();
            }
        };
        if (plugin.runtime().scheduler().runEntity(player, guardedAction)) {
            return;
        }
        if (FoliaScheduler.isOwnedByCurrentRegion(player)) {
            guardedAction.run();
        }
    }

    private boolean proxyOwnsTablist(UUID uuid) {
        return plugin.runtime().proxyOwnership() != null && plugin.runtime().proxyOwnership().ownsTablist(uuid);
    }

    private boolean suppressForProxy(Player player) {
        UUID uuid = player.getUniqueId();
        if (!proxyOwnsTablist(uuid)) {
            if (proxyPlayers.remove(uuid)) {
                sorts.forget(uuid);
            }
            return false;
        }
        if (!proxyPlayers.add(uuid)) {
            return true;
        }
        PlayerApplyQueue queue = playerApplyQueues.remove(uuid);
        if (queue != null) {
            queue.retire();
        }
        layouts.restore(player);
        sorts.forget(uuid);
        listNameSources.remove(uuid);
        if (appliedHeaderFooters.remove(uuid) != null) {
            player.setPlayerListHeaderFooter("", "");
        }
        if (appliedListNames.remove(uuid) != null) {
            player.setPlayerListName(null);
        }
        setFastNamePlayer(uuid, false);
        return true;
    }

    private void invalidateAndPush(Player player) {
        UUID uuid = player.getUniqueId();
        appliedHeaderFooters.remove(uuid);
        appliedListNames.remove(uuid);
        listNameSources.remove(uuid);
        pushNow(player);
    }

    static boolean shouldSendHeaderFooter(HeaderFooter rendered, AppliedHeaderFooter previous,
                                          long nowNanos,
                                          HeaderFooterHeartbeatCycle heartbeatCycle) {
        if (previous == null || !rendered.equals(previous.content())) {
            return true;
        }
        return nowNanos - previous.nextHeartbeatNanos() >= 0L
            && heartbeatCycle != null
            && heartbeatCycle.tryAcquire();
    }

    static boolean listNameNeedsApply(String rendered, String memoized, String serverValue) {
        return !rendered.equals(memoized) || !rendered.equals(serverValue);
    }

    static long initialHeartbeatOffsetNanos(UUID uuid) {
        long folded = uuid.getMostSignificantBits() ^ uuid.getLeastSignificantBits();
        return Math.floorMod(folded, HEADER_FOOTER_HEARTBEAT_NANOS);
    }

    static int refreshIntervalTicks(TablistDoc doc, int configuredIntervalTicks) {
        if (usesAnimatedHeaderFooter(doc)) {
            return Math.min(configuredIntervalTicks, ANIMATION_REFRESH_INTERVAL_TICKS);
        }
        return configuredIntervalTicks;
    }

    static boolean fastDriverRequired(TablistDoc doc, boolean functionsEnabled,
                                      boolean hasFastOverrides, boolean hasFastNames,
                                      int driverIntervalTicks) {
        if (!functionsEnabled || driverIntervalTicks <= ANIMATION_REFRESH_INTERVAL_TICKS) {
            return false;
        }
        return (hasFastOverrides && doc.headerFooter().enabled())
            || (hasFastNames && doc.listNames().enabled());
    }

    private static boolean usesAnimatedHeaderFooter(TablistDoc doc) {
        if (!doc.headerFooter().enabled()) {
            return false;
        }
        if (requiresFastRefresh(doc.headerFooter().presentation())) {
            return true;
        }
        for (TablistDoc.HeaderFooterVariant variant : doc.headerFooter().variants()) {
            if (requiresFastRefresh(variant.presentation())) {
                return true;
            }
        }
        return false;
    }

    private static boolean requiresFastRefresh(TablistDoc.HeaderFooterPresentation presentation) {
        return TextPipeline.requiresFastRefresh(presentation.header())
            || TextPipeline.requiresFastRefresh(presentation.footer());
    }

    private static boolean requiresFastRefresh(TabOverride override) {
        return TextPipeline.requiresFastRefresh(override.header())
            || TextPipeline.requiresFastRefresh(override.footer());
    }

    private void setFastNamePlayer(UUID uuid, boolean fast) {
        // Called for every player on every tablist tick: on Folia the drains run on per-region
        // threads, so the no-op case must not reach the shared monitor at all.
        if (fastNamePlayers.contains(uuid) == fast) {
            return;
        }
        synchronized (fastDriverLifecycle) {
            boolean changed = fast ? fastNamePlayers.add(uuid) : fastNamePlayers.remove(uuid);
            if (!changed) {
                return;
            }
            refreshFastPlayerLocked(uuid);
            reconcileFastDriverLocked();
        }
    }

    private void clearFastNamePlayers() {
        synchronized (fastDriverLifecycle) {
            fastNamePlayers.clear();
            fastPlayers.clear();
            if (doc().headerFooter().enabled()) {
                fastPlayers.addAll(fastOverridePlayers);
            }
            reconcileFastDriverLocked();
        }
    }

    private void refreshFastPlayerLocked(UUID uuid) {
        TablistDoc doc = doc();
        if ((doc.headerFooter().enabled() && fastOverridePlayers.contains(uuid))
            || (doc.listNames().enabled() && fastNamePlayers.contains(uuid))) {
            fastPlayers.add(uuid);
        } else {
            fastPlayers.remove(uuid);
        }
    }

    private final class RosterPass {
        private final List<Player> players;
        private final Map<UUID, CapturedSubject> captured = new ConcurrentHashMap<>();
        private final long epoch = driverEpoch.get();
        private final long generation = docGeneration.get();
        private final TablistRuntime runtime = activeRuntime;
        private final TablistLayoutRuntime layout = activeLayout;

        private RosterPass(List<Player> players) {
            this.players = players;
        }

        private boolean current() {
            return isActiveEpoch(epoch) && generation == docGeneration.get() && pendingRoster.get() == this;
        }

        private void capture() {
            AtomicInteger remaining = new AtomicInteger(players.size());
            for (Player player : players) {
                AtomicBoolean completed = new AtomicBoolean();
                Runnable complete = () -> {
                    if (completed.compareAndSet(false, true) && remaining.decrementAndGet() == 0) {
                        publish();
                    }
                };
                if (!FoliaScheduler.runEntity(plugin, player, () -> capturePlayer(player, complete), 0L, complete)) {
                    complete.run();
                }
            }
        }

        private void capturePlayer(Player player, Runnable complete) {
            try {
                if (!current() || !player.isOnline() || Bukkit.getPlayer(player.getUniqueId()) != player) {
                    return;
                }
                snapshots.captureOnOwner(player, Set.of("subject.name", "subject.uuid"));
                List<TextureProperty> textures = new ArrayList<>(1);
                User user = PacketEvents.getAPI() == null ? null : PacketEvents.getAPI().getPlayerManager().getUser(player);
                if (user != null && user.getProfile() != null) {
                    for (TextureProperty texture : user.getProfile().getTextureProperties()) {
                        if (texture.getName().equals("textures")) {
                            textures.add(texture);
                        }
                    }
                }
                captured.put(player.getUniqueId(), new CapturedSubject(player.getName(), player.getPing(),
                    player.hasMetadata("NPC"), List.copyOf(textures)));
                sorts.captureSubject(runtime, player, sortScope(player, player), conditionErrors);
            } catch (RoleSnapshotPendingException pending) {
                return;
            } catch (RuntimeException failure) {
                Gloss.logExceptionStackThrottled(false, "tablist-roster-capture", failure,
                    "Could not capture tablist subject %s.", player.getUniqueId());
            } finally {
                complete.run();
            }
        }

        private void publish() {
            if (!current()) {
                pendingRoster.compareAndSet(this, null);
                return;
            }
            roster = Map.copyOf(captured);
            Map<String, TablistLayoutDefinition.Skin> textures = new HashMap<>(captured.size());
            for (CapturedSubject subject : captured.values()) {
                if (!subject.textures().isEmpty()) {
                    TextureProperty texture = subject.textures().getFirst();
                    textures.put(subject.name(), new TablistLayoutDefinition.Skin(texture.getValue(), texture.getSignature()));
                }
            }
            rosterTextures = Map.copyOf(textures);
            AtomicInteger remaining = new AtomicInteger(players.size());
            for (Player viewer : players) {
                AtomicBoolean completed = new AtomicBoolean();
                Runnable complete = () -> {
                    if (completed.compareAndSet(false, true) && remaining.decrementAndGet() == 0) {
                        pendingRoster.compareAndSet(this, null);
                    }
                };
                if (!FoliaScheduler.runEntity(plugin, viewer, () -> applyViewer(viewer, complete), 0L, complete)) {
                    complete.run();
                }
            }
        }

        private void applyViewer(Player viewer, Runnable complete) {
            try {
                if (!current() || !viewer.isOnline() || Bukkit.getPlayer(viewer.getUniqueId()) != viewer
                    || suppressForProxy(viewer)) {
                    return;
                }
                sorts.applyViewer(runtime, viewer, players, TablistService.this::sortScope, conditionErrors);
                User user = PacketEvents.getAPI() == null ? null : PacketEvents.getAPI().getPlayerManager().getUser(viewer);
                boolean supportsLayout = user != null && user.getClientVersion() != null
                    && user.getClientVersion().isNewerThanOrEquals(ClientVersion.V_1_21_2);
                boolean documentVisible = runtime.documentVisible(sortScope(viewer, viewer), conditionErrors);
                layouts.apply(viewer, supportsLayout && documentVisible ? layout : null, players,
                    TablistService.this::sortScope, conditionErrors);
            } catch (RoleSnapshotPendingException pending) {
                return;
            } catch (RuntimeException failure) {
                Gloss.logExceptionStackThrottled(false, "tablist-roster-apply", failure,
                    "Could not apply tablist roster for %s.", viewer.getUniqueId());
            } finally {
                complete.run();
            }
        }
    }


    private record CapturedSubject(String name, int ping, boolean npc, List<TextureProperty> textures) {
    }

    private record TabOverride(String header, String footer) {
    }

    record HeaderFooter(String header, String footer) {
    }

    record AppliedHeaderFooter(HeaderFooter content, long nextHeartbeatNanos) {
    }

    private record ListNameSource(String substituted, long docGeneration, long emojiGeneration) {
    }

    private record HeaderFooterMemo(long docGeneration, long emojiGeneration, String header, String footer) {
    }

    record ApplyRequest(Player player, long epoch, int mode,
                        HeaderFooterHeartbeatCycle heartbeatCycle) {
        ApplyRequest merge(ApplyRequest newer) {
            if (newer.epoch != epoch) {
                return newer.epoch > epoch ? newer : this;
            }
            if (newer.mode >= mode) {
                return newer;
            }
            return this;
        }
    }

    static final class PlayerApplyQueue {
        private ApplyRequest pending;
        private boolean scheduled;
        private boolean retired;

        synchronized boolean offer(ApplyRequest request) {
            if (retired) {
                return false;
            }
            pending = pending == null ? request : pending.merge(request);
            if (scheduled) {
                return false;
            }
            scheduled = true;
            return true;
        }

        synchronized ApplyRequest next() {
            if (pending != null) {
                ApplyRequest next = pending;
                pending = null;
                return next;
            }
            scheduled = false;
            return null;
        }

        synchronized void retire() {
            retired = true;
            pending = null;
            scheduled = false;
        }

        synchronized boolean isRetired() {
            return retired;
        }
    }

    static final class HeaderFooterHeartbeatCycle {
        private final AtomicInteger remaining;

        HeaderFooterHeartbeatCycle(int limit) {
            this.remaining = new AtomicInteger(Math.max(0, limit));
        }

        boolean tryAcquire() {
            int current = remaining.get();
            while (current > 0) {
                if (remaining.compareAndSet(current, current - 1)) {
                    return true;
                }
                current = remaining.get();
            }
            return false;
        }

        int remaining() {
            return remaining.get();
        }
    }

    static final class FastDriverLifecycle {
        private int taskId = -1;
        private boolean required;

        synchronized void reconcile(boolean nextRequired, IntSupplier starter, IntConsumer canceller) {
            required = nextRequired;
            if (required && taskId == -1) {
                taskId = starter.getAsInt();
                return;
            }
            if (!required && taskId != -1) {
                int cancelledTaskId = taskId;
                taskId = -1;
                canceller.accept(cancelledTaskId);
            }
        }

        synchronized void stop(IntConsumer canceller) {
            required = false;
            if (taskId == -1) {
                return;
            }
            int cancelledTaskId = taskId;
            taskId = -1;
            canceller.accept(cancelledTaskId);
        }

        synchronized int taskId() {
            return taskId;
        }

        synchronized boolean required() {
            return required;
        }
    }

    @Override
    public Map<String, DocumentRegistry<?>> registries() {
        return Map.of("tablist", registry);
    }
}
