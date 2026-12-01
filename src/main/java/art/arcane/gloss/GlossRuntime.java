package art.arcane.gloss;

import art.arcane.gloss.animation.AnimationService;
import art.arcane.gloss.api.GlossAPIProvider;
import art.arcane.gloss.api.internal.GlossApiServiceImpl;
import art.arcane.gloss.bedrock.BedrockPolicy;
import art.arcane.gloss.bedrock.BedrockService;
import art.arcane.gloss.board.BoardService;
import art.arcane.gloss.bubble.ChatBubblesService;
import art.arcane.gloss.chat.ChatService;
import art.arcane.gloss.command.GlossCommandService;
import art.arcane.gloss.config.GlossConfigFile;
import art.arcane.gloss.config.GlossConfigLoader;
import art.arcane.gloss.config.menu.MenuCatalog;
import art.arcane.gloss.doc.DataWatchdog;
import art.arcane.gloss.drop.DropNameService;
import art.arcane.gloss.editor.BukkitEditorHost;
import art.arcane.gloss.editor.EditorService;
import art.arcane.gloss.editor.EditorSettings;
import art.arcane.gloss.editor.sync.EditorSyncDocumentKind;
import art.arcane.gloss.editor.sync.EditorWorkspace;
import art.arcane.gloss.emoji.EmojiService;
import art.arcane.gloss.entity.EntityOverlayService;
import art.arcane.gloss.group.GroupService;
import art.arcane.gloss.hologram.HologramAnimator;
import art.arcane.gloss.hologram.HologramService;
import art.arcane.gloss.image.ImageAssets;
import art.arcane.gloss.importer.HoloUiDataImporter;
import art.arcane.gloss.indicator.DamageIndicatorsService;
import art.arcane.gloss.integrate.IntegrationBridgeService;
import art.arcane.gloss.integration.ItemProviderRegistry;
import art.arcane.gloss.integration.protection.ContainerProtectionService;
import art.arcane.gloss.locale.GlossLocalization;
import art.arcane.gloss.marker.AnchorSnapshots;
import art.arcane.gloss.menu.MenuSessionManager;
import art.arcane.gloss.motd.MotdService;
import art.arcane.gloss.names.NamesService;
import art.arcane.gloss.panel.PanelRepository;
import art.arcane.gloss.panel.PanelRuntimeManager;
import art.arcane.gloss.panel.PanelService;
import art.arcane.gloss.particle.ParticleService;
import art.arcane.gloss.persistence.GlossPersistenceCoordinator;
import art.arcane.gloss.persistence.GlossProjectTransaction;
import art.arcane.gloss.preview.PreviewScaleService;
import art.arcane.gloss.preview.doc.PreviewDocumentRegistry;
import art.arcane.gloss.profile.PlayerHeadService;
import art.arcane.gloss.proxy.BackendProxyOwnership;
import art.arcane.gloss.service.BudgetedVisibilityGovernor;
import art.arcane.gloss.service.GlossAPIImpl;
import art.arcane.gloss.service.GlossIntegrationService;
import art.arcane.gloss.service.GlossLaneServices;
import art.arcane.gloss.service.GlossPlaceholderInstaller;
import art.arcane.gloss.service.GlossService;
import art.arcane.gloss.service.MetricsRuntime;
import art.arcane.gloss.service.PanelCreationService;
import art.arcane.gloss.service.VisibilityGovernor;
import art.arcane.gloss.tab.TablistService;
import art.arcane.gloss.text.TextPipeline;
import art.arcane.gloss.util.SplashScreen;
import art.arcane.gloss.util.common.PacketTeamAllocator;
import art.arcane.gloss.util.common.TeamAllocator;
import art.arcane.volmlib.integration.ReloadAware;
import art.arcane.volmlib.util.bukkit.Events;
import art.arcane.volmlib.util.bukkit.papi.PlaceholderRegistration;
import art.arcane.volmlib.util.diagnostics.BukkitDebugDump;
import art.arcane.volmlib.util.diagnostics.DebugDumpContributor;
import art.arcane.volmlib.util.hud.HudActionBar;
import art.arcane.volmlib.util.io.FileWatcher;
import art.arcane.volmlib.util.localization.BukkitLanguageSwitcher;
import art.arcane.volmlib.util.localization.LocalizationSnapshot;
import art.arcane.volmlib.util.scheduling.FoliaScheduler;
import art.arcane.volmlib.util.scheduling.SchedulerBridge;
import art.arcane.volmlib.util.scheduling.SchedulerRuntime;
import art.arcane.volmlib.util.scheduling.SchedulerUtils;
import art.arcane.volmlib.util.update.BukkitUpdateService;
import com.github.retrooper.packetevents.PacketEvents;
import com.github.retrooper.packetevents.PacketEventsAPI;
import com.github.retrooper.packetevents.manager.player.PlayerManager;
import com.github.retrooper.packetevents.manager.protocol.ProtocolManager;
import com.github.retrooper.packetevents.protocol.ConnectionState;
import com.github.retrooper.packetevents.protocol.player.ClientVersion;
import com.github.retrooper.packetevents.protocol.player.User;
import com.github.retrooper.packetevents.protocol.player.UserProfile;
import com.github.retrooper.packetevents.settings.PacketEventsSettings;
import com.google.gson.GsonBuilder;
import io.github.retrooper.packetevents.factory.spigot.SpigotPacketEventsBuilder;
import org.bukkit.Bukkit;
import org.bukkit.entity.Player;
import org.bukkit.event.server.PluginEnableEvent;

import java.io.IOException;
import java.nio.file.NoSuchFileException;
import java.util.ArrayDeque;
import java.util.Collection;
import java.util.Deque;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CompletionStage;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicLong;
import java.util.logging.Level;
import javax.imageio.ImageIO;

/** Startup, shutdown and services of the Bukkit plugin. {@link Gloss} forwards its lifecycle here. */
public final class GlossRuntime {
    private static final int BSTATS_PLUGIN_ID = 33525;
    private static final String PLACEHOLDER_API_PLUGIN = "PlaceholderAPI";
    private static final String LOCALE_WATCHDOG_ENTRY = "locale";
    private static final long CONFIG_RECONCILIATION_NANOS = TimeUnit.SECONDS.toNanos(6L);

    private final Gloss plugin;
    private final Deque<Runnable> teardowns = new ArrayDeque<>();
    private final AtomicLong configReloadGeneration = new AtomicLong();

    private SchedulerRuntime scheduler;
    private GlossConfigLoader configLoader;
    private FileWatcher configWatcher;
    private volatile GlossConfigLoader.ReloadSnapshot pendingConfigSnapshot;
    private volatile long nextConfigReconciliationNanos;
    private DataWatchdog watchdog;
    private volatile GlossConfig config;
    private BukkitLanguageSwitcher languageSwitcher;
    private CompletableFuture<Void> reloadCommit;
    private boolean disabling;
    private BukkitUpdateService updateService;
    private BukkitDebugDump debugDump;
    private TextPipeline text;
    private AnimationService animations;
    private EmojiService emoji;
    private HologramAnimator animator;
    private ParticleService particles;
    private HologramService holograms;
    private BoardService boards;
    private GroupService groups;
    private NamesService names;
    private TablistService tablist;
    private MotdService motd;
    private BackendProxyOwnership proxyOwnership;
    private ChatService chat;
    private ChatBubblesService bubbles;
    private DamageIndicatorsService indicators;
    private DropNameService drops;
    private EntityOverlayService entityOverlays;
    private GlossCommandService commands;
    private GlossAPIImpl api;
    private MetricsRuntime metrics;

    private HudActionBar hudBar;
    private GlossLocalization localization;
    private final Set<String> pendingLanguageInstalls = ConcurrentHashMap.newKeySet();
    private GlossPersistenceCoordinator persistenceCoordinator;
    private GlossProjectTransaction projectTransaction;
    private MenuCatalog menuCatalog;
    private ImageAssets imageAssets;
    private PanelService panelService;
    private PanelRuntimeManager panelRuntime;
    private PreviewDocumentRegistry previewRegistry;
    private ItemProviderRegistry itemProviders;
    private PlayerHeadService playerHeads;
    private ContainerProtectionService containerProtection;
    private MenuSessionManager sessionManager;
    private PanelCreationService panelCreation;
    private EditorService editorService;
    private GlossIntegrationService integrationService;
    private IntegrationBridgeService integrationBridge;
    private GlossApiServiceImpl apiService;
    private PlaceholderRegistration placeholderRegistration;
    private volatile Events placeholderEnableListener;
    private List<GlossService> laneServices = List.of();
    private BedrockService bedrock;
    private BedrockPolicy bedrockPolicy;
    private TeamAllocator teams;
    private VisibilityGovernor governor;
    private AnchorSnapshots anchorSnapshots;

    GlossRuntime(Gloss plugin) {
        this.plugin = plugin;
    }

    void load() {
        SpigotPacketEventsBuilder.clearBuildCache();
        PacketEventsSettings packetEventsSettings = new PacketEventsSettings().checkForUpdates(false);
        PacketEvents.setAPI(SpigotPacketEventsBuilder.buildNoCache(plugin, packetEventsSettings));
        PacketEvents.getAPI().load();
    }

    void enable() {
        disabling = false;
        reloadCommit = null;
        boolean success = true;
        Throwable startupFailure = null;
        try {
            scheduler = installSchedulerBridge();
            ImageIO.scanForPlugins();
            enableService("packetevents", this::initPacketEvents, this::terminatePacketEvents);
            persistenceCoordinator = new GlossPersistenceCoordinator();
            projectTransaction = new GlossProjectTransaction(plugin.getDataFolder().toPath());
            try {
                persistenceCoordinator.write(() -> {
                    projectTransaction.recover();
                    return null;
                });
            } catch (Exception failure) {
                throw new IllegalStateException("Unable to recover Gloss persistence", failure);
            }
            configLoader = new GlossConfigLoader(plugin.getDataFolder());
            GlossConfigFile bootConfigFile = loadBootConfig();
            if (runDataImporters()) {
                bootConfigFile = loadBootConfig();
            }
            if (persistenceCoordinator.recoveryRequired()) {
                throw new IllegalStateException("Gloss import requires persistence recovery before startup");
            }
            config = GlossConfig.from(bootConfigFile);
            configureTransactionRetention(config);
            watchdog = new DataWatchdog(plugin);
            enableService("data-watchdog", this::startDataWatchdog, this::stopDataWatchdog);
            bedrock = new BedrockService(BedrockService.Detection.parse(config.modules().bedrock().detection()));
            bedrockPolicy = new BedrockPolicy(bedrock, () -> cfg().modules().bedrock());
            PacketTeamAllocator allocator = new PacketTeamAllocator();
            allocator.configure(config.teams());
            teams = allocator;
            enableService("scoreboard-teams", allocator::enable, allocator::disable);
            governor = new BudgetedVisibilityGovernor(() -> cfg().visibility());
            anchorSnapshots = new AnchorSnapshots(plugin);
            enableService("anchor-snapshots", () -> { }, anchorSnapshots::close);
            names = new NamesService(plugin);
            enableService("names", names::enable, names::disable);
            laneServices = GlossLaneServices.create(plugin);
            for (GlossService service : laneServices) {
                service.contribute();
            }
            text = new TextPipeline(plugin);
            animations = new AnimationService(plugin);
            emoji = new EmojiService(plugin);
            animator = new HologramAnimator(plugin);
            particles = new ParticleService(plugin);
            holograms = new HologramService(plugin);
            boards = new BoardService(plugin);
            groups = new GroupService(plugin);
            tablist = new TablistService(plugin);
            imageAssets = new ImageAssets(plugin.getDataFolder(), () -> cfg().images());
            motd = new MotdService(plugin);
            proxyOwnership = new BackendProxyOwnership(plugin);
            chat = new ChatService(plugin);
            bubbles = new ChatBubblesService(plugin);
            indicators = new DamageIndicatorsService(plugin);
            drops = new DropNameService(plugin);
            entityOverlays = new EntityOverlayService(plugin);
            commands = new GlossCommandService(plugin);
            api = new GlossAPIImpl(plugin);

            enableService("proxy-ownership", proxyOwnership::enable, proxyOwnership::disable);
            enableService("text", text::enable, text::disable);
            enableService("animations", animations::enable, animations::disable);
            enableService("emoji", emoji::enable, emoji::disable);
            enableService("hologram-animator", animator::start, animator::stop);
            enableService("particles", () -> {
            }, particles::clear);
            enableService("holograms", holograms::enable, holograms::disable);
            enableService("boards", boards::enable, boards::disable);
            enableService("groups", groups::enable, groups::disable);
            enableService("tablist", tablist::enable, tablist::disable);
            enableService("motd", motd::enable, motd::disable);
            enableService("chat", chat::enable, chat::disable);
            enableService("bubbles", bubbles::enable, bubbles::disable);
            enableService("indicators", indicators::enable, indicators::disable);
            enableService("drops", drops::enable, drops::disable);
            enableService("entity-overlays", entityOverlays::enable, entityOverlays::disable);

            hudBar = new HudActionBar(plugin);
            enableService("hud", () -> {
            }, hudBar::shutdown);
            localization = new GlossLocalization(plugin.getDataFolder(), plugin.getLogger(), config.language());
            enableService("diagnostic-reports", () -> debugDump = BukkitDebugDump.create(plugin,
                new BukkitDebugDump.Options(() -> true, this::captureDiagnostics)), () -> {
                if (debugDump != null) {
                    debugDump.close();
                    debugDump = null;
                }
            });
            languageSwitcher = BukkitLanguageSwitcher.register(plugin, localization.enableLanguages(plugin),
                    new BukkitLanguageSwitcher.Options("gloss", "gloss.admin",
                            GlossCommandService.menuTheme(), localization.directorResolver(), localization.editorOptions(),
                            null, localization.updateAction(), localization.displayNames()));
            localization.sourceFailure().ifPresent(failure -> Gloss.logExceptionStack(false, failure,
                "Language source is unavailable; built-in English and installed language files remain active"));
            localization.startUpstreamCheck();
            if (!config.language().equals(localization.activeLocale())) {
                applyConfiguredLanguage(config.language());
            }
            enableService("update-notifications", () -> updateService = BukkitUpdateService.register(plugin,
                new BukkitUpdateService.Options("VolmitSoftware", "Gloss", "gloss.update",
                    () -> config.updateNotifications())), () -> {
                updateService.close();
                updateService = null;
            });
            menuCatalog = new MenuCatalog(plugin.getDataFolder());
            panelService = new PanelService(plugin);
            enableService("panels", this::startPanelService, this::stopPanelService);
            startPreviewRegistry();
            itemProviders = new ItemProviderRegistry(plugin);
            enableService("item-providers", itemProviders::activateAll, itemProviders::shutdown);
            enableService("player-heads",
                () -> playerHeads = PlayerHeadService.fromConfig(cfg().playerHeads()),
                () -> {
                    PlayerHeadService current = playerHeads;
                    playerHeads = null;
                    if (current != null) {
                        current.invalidate();
                    }
                });
            containerProtection = new ContainerProtectionService(plugin);
            enableService("protection", containerProtection::activate, containerProtection::shutdown);
            sessionManager = new MenuSessionManager();
            enableService("menus", () -> {
            }, sessionManager::destroyAll);
            panelRuntime = new PanelRuntimeManager(plugin, panelService);
            enableService("panel-runtime", () -> {
            }, panelRuntime::shutdown);
            panelCreation = new PanelCreationService(plugin);
            enableService("panel-creation", () -> {
            }, panelCreation::shutdown);
            editorService = new EditorService(plugin.getDataFolder().toPath(), new BukkitEditorHost(plugin), config.editor(),
                (EditorSettings settings) -> EditorWorkspace.of(plugin,
                    () -> GlossConfig.current().editor().maxProjectMiB() * 1024 * 1024),
                java.time.Clock.systemUTC());
            enableService("editor", this::startEditor, editorService::close);
            enableService("panel-creation-intake", () -> {
            }, panelCreation::stopAccepting);
            enableService("menu-catalog", menuCatalog::startWatching, menuCatalog::shutdown);
            enableService("image-assets", imageAssets::startWatching, imageAssets::stopWatching);
            enableService("locale-watcher", this::startLocaleWatcher, this::stopLocaleWatcher);
            enableService("preview-scale", this::startPreviewScale, PreviewScaleService::shutdown);
            plugin.getServer().getMessenger().registerOutgoingPluginChannel(plugin, "BungeeCord");
            enableService("bungee-channel", () -> {
            }, () -> plugin.getServer().getMessenger().unregisterOutgoingPluginChannel(plugin, "BungeeCord"));

            enableService("commands", commands::register, commands::shutdown);
            metrics = MetricsRuntime.start(plugin, BSTATS_PLUGIN_ID);
            integrationService = new GlossIntegrationService();
            enableService("integration", integrationService::register, integrationService::unregister);
            integrationBridge = new IntegrationBridgeService(plugin);
            enableService("integration-bridge", integrationBridge::enable, integrationBridge::disable);
            apiService = new GlossApiServiceImpl(plugin);
            enableService("api-service", () -> apiService.register(api), apiService::unregister);
            placeholderRegistration = new PlaceholderRegistration(plugin.getLogger());
            enableService("placeholders", this::installPlaceholders, this::shutdownPlaceholders);
            for (GlossService service : laneServices) {
                enableService(service.name(), service::enable, service::disable);
            }
            GlossAPIProvider.set(api);
        } catch (Throwable failure) {
            success = false;
            startupFailure = failure;
            Gloss.logExceptionStack(true, failure, "Gloss failed to enable.");
            GlossAPIProvider.set(null);
            shutdownServices();
        }

        GlossConfig activeConfig = config;
        if (!success || activeConfig == null || activeConfig.splashScreen()) {
            SplashScreen.print(plugin, success, activeConfig == null ? null : activeConfig.editor().editorUrl());
        }
        if (startupFailure != null) {
            throw propagateEnableFailure(startupFailure);
        }
    }

    static RuntimeException propagateEnableFailure(Throwable failure) {
        if (failure instanceof Error error) {
            throw error;
        }
        if (failure instanceof RuntimeException runtimeFailure) {
            return runtimeFailure;
        }
        return new IllegalStateException("Gloss failed to enable", failure);
    }

    synchronized void disable() {
        disabling = true;
        if (reloadCommit != null && !reloadCommit.isDone()) {
            reloadCommit.completeExceptionally(new IllegalStateException("Gloss disabled before reload cleanup completed"));
        }
        shutdownServices();
        SchedulerUtils.cancelPluginTasks(plugin);
        if (scheduler != null) {
            scheduler.cancelPluginTasks();
        }
        GlossAPIProvider.set(null);
    }

    synchronized CompletionStage<Void> commitReload(ReloadAware.PreUnloadReason reason) {
        if (disabling || !plugin.isEnabled()) {
            return CompletableFuture.failedFuture(new IllegalStateException("Gloss is disabled"));
        }
        if (reloadCommit != null && !reloadCommit.isCompletedExceptionally()) {
            return reloadCommit.copy();
        }
        Gloss.log(Level.INFO, "Reload commit started (%s). Tearing down Gloss sessions and PacketEvents.", reason);
        CompletableFuture<Void> completion = new CompletableFuture<>();
        reloadCommit = completion;
        try {
            CompletableFuture<Void> editors = languageSwitcher == null
                ? CompletableFuture.completedFuture(null) : languageSwitcher.closeAsync();
            editors.whenComplete((ignored, failure) -> scheduleReloadShutdown(completion, failure));
        } catch (Throwable failure) {
            completion.completeExceptionally(failure);
        }
        return completion.copy();
    }

    private void scheduleReloadShutdown(CompletableFuture<Void> completion, Throwable failure) {
        if (completion.isDone()) {
            return;
        }
        if (failure != null) {
            completion.completeExceptionally(failure);
            return;
        }
        try {
            if (!FoliaScheduler.runGlobal(plugin, () -> finishReloadShutdown(completion))) {
                completion.completeExceptionally(new IllegalStateException("Gloss reload shutdown scheduling was rejected"));
            }
        } catch (Throwable schedulingFailure) {
            completion.completeExceptionally(schedulingFailure);
        }
    }

    private synchronized void finishReloadShutdown(CompletableFuture<Void> completion) {
        if (completion.isDone()) {
            return;
        }
        try {
            shutdownServices();
            SchedulerUtils.cancelPluginTasks(plugin);
            if (scheduler != null) {
                scheduler.cancelPluginTasks();
            }
            completion.complete(null);
        } catch (Throwable failure) {
            completion.completeExceptionally(failure);
        }
    }

    /**
     * Data imports cycle every service so imported documents are re-read even when gloss.toml
     * settings have not changed.
     */
    public void reloadAll() {
        configReloadGeneration.incrementAndGet();
        pendingConfigSnapshot = null;
        try {
            applyReloadedConfig(true);
        } finally {
            DataWatchdog current = watchdog;
            if (current != null) {
                current.deferAutomaticPass();
            }
        }
    }

    public CompletableFuture<Void> publishEditorSyncRuntime(
        Set<EditorSyncDocumentKind> changedKinds,
        boolean imagesChanged
    ) {
        Set<EditorSyncDocumentKind> kinds = Set.copyOf(changedKinds);
        CompletableFuture<Void> publication = new CompletableFuture<>();
        boolean accepted = SchedulerUtils.runGlobal(plugin, () -> {
            try {
                for (EditorSyncDocumentKind kind : EditorSyncDocumentKind.ORDERED) {
                    if (kind != EditorSyncDocumentKind.PANEL && kinds.contains(kind)) {
                        kind.reload(plugin);
                    }
                }
                if (imagesChanged) {
                    imageAssets.publishEditorSyncChanges();
                }
                if (kinds.contains(EditorSyncDocumentKind.PANEL)) {
                    EditorSyncDocumentKind.PANEL.reload(plugin);
                }
                publication.complete(null);
            } catch (IOException | RuntimeException failure) {
                publication.completeExceptionally(failure);
            }
        });
        if (!accepted) {
            publication.completeExceptionally(
                new IllegalStateException("unable to schedule editor sync runtime publication"));
        }
        return publication;
    }

    private void applyReloadedConfig(boolean cycleEveryService) {
        applyReloadedConfig(cycleEveryService, null);
    }

    private boolean applyReloadedConfig(
        boolean cycleEveryService,
        GlossConfigLoader.ReloadSnapshot reloadSnapshot
    ) {
        GlossConfigFile reloaded;
        try {
            reloaded = reloadSnapshot == null
                ? configLoader.loadForReload()
                : configLoader.loadForReload(reloadSnapshot);
        } catch (IOException failure) {
            Gloss.logExceptionStack(false, failure,
                "gloss.toml is invalid; keeping the last good configuration.");
            return false;
        }
        GlossConfig previous = config;
        GlossConfig next = GlossConfig.from(reloaded);
        config = next;
        configureTransactionRetention(next);
        if (updateService != null) {
            updateService.reconfigure();
        }
        reloadServices(previous, next, cycleEveryService);
        applyMergedConfigHooks(previous, next, cycleEveryService);
        Gloss.info("Reloaded in-place from disk.");
        return true;
    }

    /**
     * A service reload re-parses that service's documents and, for holograms, despawns and respawns
     * every display it owns. On the watchdog path that cost is only owed to services whose own
     * config section actually moved — editing an unrelated key in gloss.toml used to respawn every
     * hologram on the server. The sections are records, so an unchanged section compares equal.
     * Documents themselves keep hot-reloading through their own watchdog entries either way.
     */
    private void reloadServices(GlossConfig previous, GlossConfig next, boolean cycleEveryService) {
        if (teams instanceof PacketTeamAllocator allocator && (previous == null || !previous.teams().equals(next.teams()))) {
            allocator.configure(next.teams());
        }
        if (bedrock != null) {
            bedrock.detection(BedrockService.Detection.parse(next.modules().bedrock().detection()));
        }
        if (previous == null || cycleEveryService) {
            names.reload();
            for (GlossService service : laneServices) {
                service.reload();
            }
            text.reload();
            animations.reload();
            emoji.reload();
            holograms.reload();
            boards.reload();
            groups.reload();
            tablist.reload();
            motd.reload();
            bubbles.reload();
            indicators.reload();
            drops.reload();
            entityOverlays.reload();
            return;
        }
        if (!previous.text().equals(next.text())) {
            text.reload();
        }
        if (!previous.animations().equals(next.animations())) {
            animations.reload();
        }
        if (!previous.emoji().equals(next.emoji())) {
            emoji.reload();
        }
        if (!previous.holograms().equals(next.holograms())) {
            holograms.reload();
            entityOverlays.reload();
        } else if (previous.text().functions() != next.text().functions()
            || previous.particles().enabled() != next.particles().enabled()) {
            holograms.requestDriverIntervalReconcile();
        }
        if (!previous.boards().equals(next.boards())) {
            boards.reload();
        }
        if (!previous.groups().equals(next.groups())) {
            groups.reload();
        }
        if (!previous.tablist().equals(next.tablist())) {
            tablist.reload();
        }
        if (!previous.motd().equals(next.motd())) {
            motd.reload();
        }
        if (!previous.bubbles().equals(next.bubbles())) {
            bubbles.reload();
        }
        if (!previous.indicators().equals(next.indicators())) {
            indicators.reload();
        }
        if (!previous.drops().equals(next.drops()) || !previous.realDrops().equals(next.realDrops())) {
            drops.reload();
        }
        for (GlossService service : laneServices) {
            if (service.reloadOnConfigChange(previous, next)) {
                service.reload();
            }
        }
    }

    private GlossConfigFile loadBootConfig() {
        try {
            return configLoader.loadForBoot();
        } catch (IOException failure) {
            throw new IllegalStateException("Unable to load gloss.toml", failure);
        }
    }

    /**
     * The data importers run before the boot configuration is snapshotted and before the
     * DataWatchdog and every service constructs — MenuCatalog
     * scans menus/ in its constructor and PanelService/registries scan on start, so imported files
     * must already be in place. Importer failures never abort enable.
     */
    private boolean runDataImporters() {
        try {
            HoloUiDataImporter holoUiImporter = new HoloUiDataImporter(plugin.getDataFolder(),
                new HoloUiDataImporter.Services(configLoader, projectTransaction, persistenceCoordinator));
            if (holoUiImporter.shouldRun()) {
                return holoUiImporter.run(false).applied();
            }
        } catch (RuntimeException failure) {
            Gloss.logExceptionStack(false, failure, "HoloUi data import failed; continuing enable.");
        }
        return false;
    }

    private void configureTransactionRetention(GlossConfig current) {
        GlossConfig.History history = current.modules().history();
        projectTransaction.configureRetention(new GlossProjectTransaction.RetentionPolicy(
            history.maxTransactionBackups(), history.maxTransactionBackupBytes()));
    }

    private void pruneTransactionRetention() {
        if (!projectTransaction.retentionPending()) {
            return;
        }
        persistenceCoordinator.tryRead(() -> {
            try {
                projectTransaction.pruneRetainedBackups();
            } catch (IOException failure) {
                Gloss.logExceptionStack(false, failure, "Transaction backup retention could not finish.");
            }
        });
    }

    private void startDataWatchdog() {
        FileWatcher previous = configWatcher;
        configWatcher = new FileWatcher(configLoader.file());
        nextConfigReconciliationNanos = System.nanoTime() + CONFIG_RECONCILIATION_NANOS;
        if (previous != null) {
            previous.close();
        }
        watchdog.register("config", this::configWatchTick);
        watchdog.register("transaction-retention", this::pruneTransactionRetention);
        watchdog.start(config.hotload().watchIntervalTicks());
    }

    private void stopDataWatchdog() {
        watchdog.stop();
        watchdog.unregister("config");
        watchdog.unregister("transaction-retention");
        FileWatcher previous = configWatcher;
        configWatcher = null;
        if (previous != null) {
            previous.close();
        }
    }

    /**
     * The language file rides the watchdog as its own entry. It used to be a tail call on the menu
     * pass, which meant a menu folder that failed to poll took the locale reload down with it.
     */
    private void startLocaleWatcher() {
        watchdog.register(LOCALE_WATCHDOG_ENTRY, () -> {
            if (localization.update()) {
                watchdog.recordHotload("languages", 1);
            }
        });
    }

    public BukkitDebugDump debugDump() {
        return debugDump;
    }

    private DebugDumpContributor.Report captureDiagnostics() {
        GlossConfig current = cfg();
        Map<String, Object> values = new LinkedHashMap<>();
        values.put("cadenceUnits", "server ticks; configured schedules, not measured wall-clock latency");
        if (boards != null) {
            values.put("boards", boards.cadenceSnapshot());
        }
        if (tablist != null) {
            values.put("tablist", tablist.cadenceSnapshot());
        }
        values.put("panels", current.panels());
        values.put("temporaryDisplays", Map.of(
            "updateIntervalTicks", current.holograms().temporaryUpdateIntervalTicks(),
            "maxActiveBubbles", current.bubbles().maxActive(),
            "maxActiveIndicators", current.indicators().maxActive()));
        if (integrationBridge != null) {
            values.put("integration", integrationBridge.bridge().diagnosticSnapshot());
        }
        if (projectTransaction != null) {
            values.put("transactionRetention", projectTransaction.retentionStatus());
        }
        if (localization != null) {
            values.put("languages", localization.diagnostics());
        }
        Map<String, Object> captured = Map.copyOf(values);
        return () -> new GsonBuilder().setPrettyPrinting().create().toJson(captured);
    }

    public BukkitLanguageSwitcher languageSwitcher() {
        return languageSwitcher;
    }

    public synchronized void selectLanguage(String locale, LocalizationSnapshot snapshot) throws IOException {
        if (!locale.equals(config.language())) {
            configLoader.saveLanguage(locale);
            config = config.withLanguage(locale);
        }
        localization.install(locale, snapshot);
    }

    private void applyConfiguredLanguage(String locale) {
        GlossLocalization current = localization;
        if (!current.needsInstall(locale)) {
            current.reloadConfigured(locale);
            return;
        }
        if (!pendingLanguageInstalls.add(locale)) {
            return;
        }
        current.requestInstall(locale).whenComplete((content, failure) -> {
            pendingLanguageInstalls.remove(locale);
            if (failure != null) {
                Gloss.logExceptionStack(false, failure, "Unable to install Gloss language %s; the current language remains active",
                    locale);
                return;
            }
            Gloss.info("Installed Gloss language %s.", locale);
            if (plugin.isEnabled() && localization == current && locale.equals(cfg().language())) {
                current.reloadConfigured(locale);
            }
        });
    }

    private void stopLocaleWatcher() {
        if (languageSwitcher != null) {
            languageSwitcher.close();
            languageSwitcher = null;
        }
        watchdog.unregister(LOCALE_WATCHDOG_ENTRY);
        if (localization != null) {
            localization.close();
        }
    }

    /**
     * Runs on the watchdog IO thread. Snapshot capture and self-write comparison happen here; the
     * reload itself cycles services that spawn entities and send packets, so it hops to the server
     * context. Two consecutive passes must see the same bytes before an automatic apply starts.
     */
    private void configWatchTick() {
        long reloadGeneration = configReloadGeneration.get();
        FileWatcher watcher = configWatcher;
        if (watcher == null) {
            return;
        }
        boolean watcherChanged = watcher.checkModifiedEvents();
        long now = System.nanoTime();
        boolean reconciliationDue = now >= nextConfigReconciliationNanos;
        if (reconciliationDue) {
            nextConfigReconciliationNanos = now + CONFIG_RECONCILIATION_NANOS;
        }
        if (!watcherChanged && pendingConfigSnapshot == null && !reconciliationDue) {
            return;
        }
        GlossConfigLoader.ReloadSnapshot snapshot;
        try {
            snapshot = configLoader.captureReloadSnapshot();
        } catch (NoSuchFileException missing) {
            pendingConfigSnapshot = null;
            return;
        } catch (IOException failure) {
            throw new IllegalStateException("Could not capture a stable gloss.toml snapshot", failure);
        }
        boolean selfWrite = configLoader.isSelfWrite(snapshot);
        if (!watcherChanged && selfWrite) {
            pendingConfigSnapshot = null;
            return;
        }
        if (selfWrite) {
            pendingConfigSnapshot = null;
            return;
        }
        GlossConfigLoader.ReloadSnapshot pending = pendingConfigSnapshot;
        if (pending == null || !pending.sha256().equals(snapshot.sha256())) {
            pendingConfigSnapshot = snapshot;
            return;
        }
        pendingConfigSnapshot = null;
        Gloss.info("gloss.toml changed on disk; reloading.");
        if (SchedulerUtils.runGlobal(plugin, () -> {
            if (reloadGeneration == configReloadGeneration.get()
                && applyReloadedConfig(false, snapshot)) {
                watchdog.recordHotload("gloss.toml", 1);
            }
        })) {
            return;
        }
        pendingConfigSnapshot = snapshot;
        Gloss.warnThrottled("config-hotload-scheduling",
            "gloss.toml reload could not be scheduled onto the server thread; skipping this pass.");
    }

    private void applyMergedConfigHooks(GlossConfig previous, GlossConfig next, boolean cycleEveryService) {
        if (editorService != null && !previous.editor().equals(next.editor())) {
            editorService.settings(next.editor());
        }
        if (menuCatalog != null
            && (cycleEveryService || !previous.menus().enabled() && next.menus().enabled())) {
            menuCatalog.loadShippedDefaults(next.menus().enabled());
        }
        if (localization != null) {
            if (!previous.language().equals(next.language())) {
                applyConfiguredLanguage(next.language());
            } else if (cycleEveryService) {
                applyConfiguredLanguage(next.language());
            }
        }
        if (previous.metrics() != next.metrics()) {
            if (metrics != null) {
                metrics.shutdown();
                metrics = null;
            }
            if (next.metrics()) {
                metrics = MetricsRuntime.start(plugin, BSTATS_PLUGIN_ID);
            }
        }
        if (sessionManager != null) {
            sessionManager.controlHitboxDebug(next.debug().hitbox());
            sessionManager.controlPositionDebug(next.debug().position());
        }
        boolean scaleChanged = previous.menus().uiScale() != next.menus().uiScale();
        if (scaleChanged) {
            if (itemProviders != null) {
                itemProviders.invalidate();
            }
            if (sessionManager != null) {
                sessionManager.refreshVisuals();
            }
            if (panelRuntime != null) {
                panelRuntime.refreshVisuals();
            }
        }
        if (playerHeads != null && !previous.playerHeads().equals(next.playerHeads())) {
            // TTLs and the cache ceiling are baked into the service, and an operator who just fixed
            // a name or flipped resolution on should see it on the next refresh, not in six hours.
            PlayerHeadService previousHeads = playerHeads;
            playerHeads = PlayerHeadService.fromConfig(next.playerHeads());
            previousHeads.invalidate();
            if (sessionManager != null) {
                sessionManager.refreshVisuals();
            }
            if (panelRuntime != null) {
                panelRuntime.refreshVisuals();
            }
        }
        boolean customItemsChanged = previous.customItems().enabled() != next.customItems().enabled()
            || !previous.customItems().providers().equals(next.customItems().providers());
        if (customItemsChanged && itemProviders != null) {
            itemProviders.reload();
        }
        if (previous.hotload().watchIntervalTicks() != next.hotload().watchIntervalTicks()) {
            watchdog.restart(next.hotload().watchIntervalTicks());
        }
        if (integrationBridge != null
            && !previous.integration().equals(next.integration())) {
            integrationBridge.restart(next.integration().sampleIntervalTicks());
        }
    }

    public SchedulerRuntime scheduler() {
        return scheduler;
    }

    public DataWatchdog watchdog() {
        return watchdog;
    }

    public GlossConfigLoader configLoader() {
        return configLoader;
    }

    public GlossConfig cfg() {
        return config;
    }

    public TextPipeline text() {
        return text;
    }

    public AnimationService animations() {
        return animations;
    }

    public EmojiService emoji() {
        return emoji;
    }

    public HologramAnimator animator() {
        return animator;
    }

    public ParticleService particles() {
        return particles;
    }

    public HologramService holograms() {
        return holograms;
    }

    public BoardService boards() {
        return boards;
    }

    public NamesService names() {
        return names;
    }

    public GroupService groups() {
        return groups;
    }

    public TablistService tablist() {
        return tablist;
    }

    public BackendProxyOwnership proxyOwnership() {
        return proxyOwnership;
    }

    public MotdService motd() {
        return motd;
    }

    public ChatService chat() {
        return chat;
    }

    public ChatBubblesService bubbles() {
        return bubbles;
    }

    public DamageIndicatorsService indicators() {
        return indicators;
    }

    public DropNameService drops() {
        return drops;
    }

    public EntityOverlayService entityOverlays() {
        return entityOverlays;
    }

    public HudActionBar getHudBar() {
        return hudBar;
    }

    public BedrockService bedrock() {
        return bedrock;
    }

    public BedrockPolicy bedrockPolicy() {
        return bedrockPolicy;
    }

    public TeamAllocator teams() {
        return teams;
    }

    public AnchorSnapshots anchorSnapshots() {
        return anchorSnapshots;
    }

    public VisibilityGovernor governor() {
        return governor;
    }

    public List<GlossService> laneServices() {
        return laneServices;
    }

    /** The lane service of the given type, or null when no lane registered one. */
    public <T extends GlossService> T service(Class<T> type) {
        if (laneServices == null) {
            return null;
        }
        for (GlossService service : laneServices) {
            if (type.isInstance(service)) {
                return type.cast(service);
            }
        }
        return null;
    }

    public GlossLocalization getLocalization() {
        return localization;
    }

    public GlossPersistenceCoordinator getPersistenceCoordinator() {
        return persistenceCoordinator;
    }

    public GlossProjectTransaction getProjectTransaction() {
        return projectTransaction;
    }

    public MenuCatalog getMenuCatalog() {
        return menuCatalog;
    }

    public ImageAssets getImageAssets() {
        return imageAssets;
    }

    public PanelService getPanelService() {
        return panelService;
    }

    public PanelRuntimeManager getPanelRuntime() {
        return panelRuntime;
    }

    /** Null before enable finishes, and for the whole run when {@code previews.enabled} is false. */
    public PreviewDocumentRegistry getPreviewRegistry() {
        return previewRegistry;
    }

    public ItemProviderRegistry getItemProviders() {
        return itemProviders;
    }

    /**
     * The player-head profile cache. Null before enable finishes and after disable, which every
     * caller already treats as "no head resolved yet" rather than an error.
     */
    public PlayerHeadService playerHeads() {
        return playerHeads;
    }

    public ContainerProtectionService getContainerProtection() {
        return containerProtection;
    }

    public MenuSessionManager getSessionManager() {
        return sessionManager;
    }

    public PanelCreationService getPanelCreationService() {
        return panelCreation;
    }

    public EditorService getEditorService() {
        return editorService;
    }

    public GlossIntegrationService getIntegrationService() {
        return integrationService;
    }

    public IntegrationBridgeService getIntegrationBridge() {
        return integrationBridge;
    }

    public GlossApiServiceImpl getApiService() {
        return apiService;
    }

    public PlaceholderRegistration getPlaceholderRegistration() {
        return placeholderRegistration;
    }

    private void initPacketEvents() {
        prewarmPacketEventsUsers();
        try {
            PacketEvents.getAPI().init();
        } catch (NullPointerException ex) {
            if (!isPacketEventsUserBindFailure(ex)) {
                throw ex;
            }
            prewarmPacketEventsUsers();
            PacketEvents.getAPI().init();
        }
    }

    private void terminatePacketEvents() {
        if (PacketEvents.getAPI() != null) {
            PacketEvents.getAPI().terminate();
        }
        SpigotPacketEventsBuilder.clearBuildCache();
    }

    private void startPanelService() {
        if (!config.panels().enabled()) {
            return;
        }
        panelService.start();
        watchdog.register(PanelRepository.DIRECTORY_NAME, panelService::poll);
    }

    private void stopPanelService() {
        watchdog.unregister(PanelRepository.DIRECTORY_NAME);
        panelService.shutdown();
    }

    /**
     * Constructing the registry extracts fourteen shipped documents into {@code previews/}. With
     * previews off there is nothing to serve them to, so the registry is never built and the folder
     * is never created; every caller of {@link #getPreviewRegistry()} already reads it as nullable.
     */
    private void startPreviewRegistry() {
        if (!config.previews().enabled()) {
            return;
        }
        previewRegistry = new PreviewDocumentRegistry(plugin.getDataFolder());
        enableService("previews", previewRegistry::startWatching, previewRegistry::stopWatching);
    }

    private void startPreviewScale() {
        if (!config.previews().enabled()) {
            return;
        }
        PreviewScaleService.init(plugin);
    }

    private void startEditor() {
        try {
            editorService.start();
        } catch (IOException | RuntimeException failure) {
            Gloss.logExceptionStack(true, failure,
                "The web editor was disabled: " + failure.getMessage() + ". /gloss editor stays unavailable until "
                    + "the problem is fixed and the server restarts.");
        }
    }

    private void installPlaceholders() {
        if (tryInstallPlaceholders() || placeholderEnableListener != null) {
            return;
        }
        placeholderEnableListener = Events.listen(plugin, PluginEnableEvent.class, event -> {
            if (!PLACEHOLDER_API_PLUGIN.equals(event.getPlugin().getName())) {
                return;
            }
            if (tryInstallPlaceholders()) {
                stopPlaceholderWatch();
            }
        });
    }

    private boolean tryInstallPlaceholders() {
        if (placeholderRegistration.isRegistered()) {
            return true;
        }
        if (!PlaceholderRegistration.isPlaceholderApiEnabled()) {
            return false;
        }
        GlossPlaceholderInstaller.install(placeholderRegistration, sessionManager.getOpenMenus(), plugin.getLogger());
        return placeholderRegistration.isRegistered();
    }

    private void stopPlaceholderWatch() {
        Events listener = placeholderEnableListener;
        if (listener == null) {
            return;
        }
        placeholderEnableListener = null;
        listener.unregister();
    }

    private void shutdownPlaceholders() {
        stopPlaceholderWatch();
        placeholderRegistration.unregister();
    }

    private void prewarmPacketEventsUsers() {
        PacketEventsAPI<?> api = PacketEvents.getAPI();
        if (api == null) {
            return;
        }
        PlayerManager playerManager = api.getPlayerManager();
        ProtocolManager protocolManager = api.getProtocolManager();
        ClientVersion fallbackVersion = api.getServerManager().getVersion().toClientVersion();
        Collection<? extends Player> onlinePlayers = Bukkit.getOnlinePlayers();
        for (Player player : onlinePlayers) {
            Object channel = playerManager.getChannel(player);
            if (channel == null) {
                continue;
            }
            User existingUser = protocolManager.getUser(channel);
            if (existingUser != null) {
                continue;
            }
            UserProfile profile = new UserProfile(player.getUniqueId(), player.getName());
            User newUser = new User(channel, ConnectionState.PLAY, fallbackVersion, profile);
            protocolManager.setUser(channel, newUser);
        }
    }

    private boolean isPacketEventsUserBindFailure(Throwable throwable) {
        Throwable current = throwable;
        while (current != null) {
            for (StackTraceElement element : current.getStackTrace()) {
                if (element.getClassName().endsWith("SpigotChannelInjector")
                    && element.getMethodName().equals("updatePlayer")) {
                    return true;
                }
            }
            current = current.getCause();
        }
        return false;
    }

    private void enableService(String system, Runnable starter, Runnable stopper) {
        starter.run();
        teardowns.push(() -> shutdownQuietly(stopper, system));
    }

    private void shutdownServices() {
        if (api != null) {
            api.close();
        }
        DataWatchdog currentWatchdog = watchdog;
        if (currentWatchdog != null) {
            currentWatchdog.stop();
        }
        if (metrics != null) {
            metrics.shutdown();
            metrics = null;
        }
        while (!teardowns.isEmpty()) {
            teardowns.pop().run();
        }
    }

    private void shutdownQuietly(Runnable action, String system) {
        try {
            action.run();
        } catch (Throwable failure) {
            Gloss.logExceptionStack(false, failure, "Failed to shut down %s.", system);
        }
    }

    private SchedulerRuntime installSchedulerBridge() {
        SchedulerRuntime runtime = new SchedulerRuntime(
            () -> plugin,
            this::runAsyncTask,
            Gloss::verbose,
            Gloss::warn,
            throwable -> Gloss.logExceptionStack(true, throwable, "Gloss scheduler error.")
        );

        SchedulerBridge.setSyncScheduler(runtime::s);
        SchedulerBridge.setDelayedSyncScheduler(runtime::s);
        SchedulerBridge.setAsyncScheduler(runnable -> runtime.a(runnable, 0));
        SchedulerBridge.setDelayedAsyncScheduler(runtime::a);
        SchedulerBridge.setSyncRepeatingScheduler(runtime::sr);
        SchedulerBridge.setAsyncRepeatingScheduler(runtime::ar);
        SchedulerBridge.setCancelScheduler(runtime::csr);
        SchedulerBridge.setErrorHandler(throwable -> Gloss.logExceptionStack(true, throwable, "Gloss scheduler error."));
        SchedulerBridge.setInfoLogger(Gloss::verbose);
        return runtime;
    }

    private void runAsyncTask(Runnable runnable) {
        if (!FoliaScheduler.runAsync(plugin, runnable)) {
            Gloss.logThrottled(Level.WARNING, "async-task-rejected",
                "An asynchronous Gloss task was rejected by the scheduler and did not run.");
        }
    }
}
