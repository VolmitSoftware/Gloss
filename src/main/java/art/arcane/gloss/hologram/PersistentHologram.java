package art.arcane.gloss.hologram;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.menu.DisplayEntityGroup;
import art.arcane.gloss.menu.DisplayEntityManager;
import art.arcane.gloss.service.VisibilityGovernor;
import art.arcane.gloss.bedrock.BedrockPolicy;
import art.arcane.gloss.bedrock.BedrockSurface;
import art.arcane.gloss.api.AnchoredHologram;
import art.arcane.gloss.api.HologramBox;
import art.arcane.gloss.api.HologramPresentation;
import art.arcane.gloss.api.IconDisplayStyle;
import art.arcane.gloss.config.action.MenuActionData;
import art.arcane.gloss.doc.DocumentEnvelope;
import art.arcane.gloss.api.ParticleLayer;
import art.arcane.gloss.condition.ShowCondition;
import art.arcane.gloss.particle.ParticleFrame;
import art.arcane.gloss.particle.ParticleRect;
import art.arcane.gloss.particle.ParticleText;
import art.arcane.gloss.particle.ParticleTextLayout;
import art.arcane.gloss.text.TextPipeline;
import art.arcane.gloss.util.common.DisplayEntity;
import art.arcane.gloss.util.common.PacketUtils;
import art.arcane.gloss.util.common.TextUtils;
import com.github.retrooper.packetevents.wrapper.PacketWrapper;
import com.github.retrooper.packetevents.protocol.entity.type.EntityTypes;
import org.bukkit.Bukkit;
import org.bukkit.Location;
import org.bukkit.World;
import org.bukkit.entity.Display;
import org.bukkit.entity.Player;
import org.bukkit.entity.TextDisplay;
import org.bukkit.util.Vector;
import com.github.retrooper.packetevents.util.Vector3f;
import net.kyori.adventure.text.Component;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicLong;
import java.util.function.Consumer;
import java.util.function.UnaryOperator;

final class PersistentHologram implements AnchoredHologram {
    private static final double POSITION_EPSILON_SQUARED = 1.0E-6D;
    /**
     * One resolved line list: the authored source, the text rows and their per-line show
     * conditions, and the object lines drawn as their own display entities. A paged hologram keeps
     * one set per page.
     */
    private record LineSet(List<HologramLine> source, List<String> lines, List<ShowCondition> conditions,
                           List<HologramLine> objects, int flags, long generation, boolean fastRefresh,
                           boolean conditional, boolean rawEntities, boolean scaledText) {
        boolean viewerObjects() {
            return rawEntities || scaledText;
        }
    }

    private static final LineSet EMPTY_LINES = new LineSet(List.of(), List.of(), List.of(), List.of(),
        0, 0L, false, false, false, false);

    private record AnchorState(String worldName, double x, double y, double z, long generation) {
    }

    record TickAnchor(long generation, Location location) {
    }

    private record DependencyMemo(long lineGeneration, long animationGeneration, long renderGeneration,
                                  boolean viewerSpecific, boolean fastDynamic, boolean dynamicText,
                                  boolean animated) {
    }

    private record AppliedAnchor(long generation, Location location) {
    }

    private record SharedText(long generation, long emojiGeneration, long renderGeneration, long refreshAfterMs, String text) {
    }

    private record StaticSegments(long generation, long emojiGeneration, long renderGeneration, String[] segments) {
    }

    private record SharedAnimation(long generation, long emojiGeneration, long renderGeneration,
                                   long animationGeneration, long refreshAfterMs, AnimationTemplate template) {
    }

    private record ViewerAnimation(long lineGeneration, long emojiGeneration, long renderGeneration,
                                   long animationGeneration, long refreshAfterMs,
                                   AnimationTemplate template) {
    }

    private record ViewerRender(long lineGeneration, long emojiGeneration, long renderGeneration,
                                long refreshAfterMs, String text) {
    }

    private record PresentationMemo(long tick, long generation, String page, ResolvedPresentation presentation) {}
    private record VisibilityMemo(ShowCondition condition, long generation, long nextTick, boolean visible) {}

    private record VariantMatch(HologramDoc.Variant variant, ShowCondition condition) {}

    private record ResolvedPresentation(String key, LineSet lines, IconDisplayStyle style,
                                        HologramBox box, List<ParticleLayer> particles) {}

    private record SpawnedObjects(Player player, String pageKey, int[] entityIds, DisplayEntityGroup group) {
    }

    private record ScaledTextRender(long lineGeneration, long emojiGeneration, long renderGeneration,
                                    long animationGeneration, long refreshAfterMs, boolean dynamic, String text) {
    }

    private final HologramService service;
    private final String id;
    private final String animatorGroup;
    private final String admissionWorkKey;
    private final String particlesWorkKey;
    private final String boxWorkKey;
    private final Object linesLock;
    private final Map<UUID, ViewerRender> viewerRendered;
    private final Map<UUID, ViewerAnimation> viewerAnimations;
    private final Map<UUID, Player> activeViewers;
    private final Map<UUID, Boolean> shownViewers = new ConcurrentHashMap<>();
    private final Map<UUID, VisibilityMemo> visibilityMemos = new ConcurrentHashMap<>();
    private final DisplayRefreshClock motionClock = new DisplayRefreshClock();
    private final Set<UUID> untrackedViewers = ConcurrentHashMap.newKeySet();
    private final Set<UUID> trackingChangedViewers = ConcurrentHashMap.newKeySet();
    private final AtomicBoolean sharedSpawning;
    private final Map<String, LineSet> pageSets = new ConcurrentHashMap<>();
    private final Map<String, List<HologramLineRenderer.ObjectLine>> objectsByPage = new ConcurrentHashMap<>();
    private final Map<UUID, SpawnedObjects> objectViewers = new ConcurrentHashMap<>();
    private final Map<UUID, Map<Integer, ScaledTextRender>> scaledTexts = new ConcurrentHashMap<>();
    private final Map<Long, StaticSegments> staticSegmentsByGeneration = new ConcurrentHashMap<>();
    private final AtomicLong lineGenerations = new AtomicLong();
    private volatile List<HologramDoc.Variant> variants = List.of();
    private volatile List<VariantMatch> variantMatches = List.of();
    private final Map<String, ResolvedPresentation> presentations = new ConcurrentHashMap<>();
    private final Map<UUID, PresentationMemo> viewerPresentations = new ConcurrentHashMap<>();
    private final Map<UUID, IconDisplayStyle> viewerStyles = new ConcurrentHashMap<>();
    private final Map<UUID, List<HologramPage>> visiblePages = new ConcurrentHashMap<>();
    private volatile LineSet lineSet;
    private volatile List<HologramPage> pages = List.of();
    private volatile List<MenuActionData> actions = List.of();
    private volatile HologramDoc.Hitbox hitbox;
    private volatile Location objectAnchor;
    private volatile long objectLinesGeneration = Long.MIN_VALUE;
    private volatile AnchorState anchorState;
    private final Object decorationLock = new Object();
    private final Map<UUID, TextDisplayDecoration> viewerDecorations = new ConcurrentHashMap<>();
    private final Map<UUID, Player> decorationViewers = new ConcurrentHashMap<>();
    private volatile TextDisplayDecoration sharedDecoration;
    private volatile TextFrameSource sharedFrames;
    private volatile IconDisplayStyle style;
    private volatile HologramBox box;
    private volatile double yaw;
    private volatile double pitch;
    private volatile double viewDistance = 48.0D;
    private volatile int refreshTicks = 10;
    private volatile DisplayRefresh refresh = DisplayRefresh.DEFAULTS;
    private volatile long nextRefreshTick;
    private volatile List<ParticleLayer> particleLayers;
    private volatile long revision;
    private volatile AppliedAnchor appliedAnchor;
    private volatile TextDisplay sharedDisplay;
    private volatile int sharedEntityId;
    private volatile boolean personalizedDisplay;
    private volatile String sharedRendered;
    private volatile SharedText sharedTextCache;
    private volatile SharedAnimation sharedAnimationCache;
    private volatile DependencyMemo dependencyMemo;
    private volatile ShowCondition show = ShowCondition.ALWAYS;
    private final ViewerDisplayBudget displayBudget;

    PersistentHologram(HologramService service, String id, Location location) {
        this.service = service;
        this.displayBudget = new ViewerDisplayBudget(service.plugin(), () -> VisibilityGovernor.Surface.HOLOGRAM);
        this.id = id;
        this.animatorGroup = "holo:" + id;
        this.admissionWorkKey = id + "#admission";
        this.particlesWorkKey = id + "#particles";
        this.boxWorkKey = id + "#box";
        this.linesLock = new Object();
        this.lineSet = EMPTY_LINES;
        this.viewerRendered = new ConcurrentHashMap<>();
        this.viewerAnimations = new ConcurrentHashMap<>();
        this.activeViewers = new ConcurrentHashMap<>();
        this.sharedSpawning = new AtomicBoolean();
        this.revision = 0L;
        World world = Objects.requireNonNull(location.getWorld(), "Hologram location requires a loaded world.");
        this.anchorState = new AnchorState(world.getName(), location.getX(), location.getY(),
            location.getZ(), 0L);
        this.style = IconDisplayStyle.hologramDefaults();
        this.box = HologramBox.defaults();
        this.yaw = 0.0D;
        this.pitch = 0.0D;
        this.particleLayers = List.of();
    }

    PersistentHologram(HologramService service, String id, HologramDoc doc) {
        this.service = service;
        this.displayBudget = new ViewerDisplayBudget(service.plugin(), () -> VisibilityGovernor.Surface.HOLOGRAM);
        this.id = id;
        this.animatorGroup = "holo:" + id;
        this.admissionWorkKey = id + "#admission";
        this.particlesWorkKey = id + "#particles";
        this.boxWorkKey = id + "#box";
        this.linesLock = new Object();
        this.lineSet = EMPTY_LINES;
        this.viewerRendered = new ConcurrentHashMap<>();
        this.viewerAnimations = new ConcurrentHashMap<>();
        this.activeViewers = new ConcurrentHashMap<>();
        this.sharedSpawning = new AtomicBoolean();
        this.revision = 0L;
        apply(doc);
    }

    @Override
    public String id() {
        return id;
    }

    @Override
    public Location location() {
        TickAnchor snapshot = tickAnchor();
        return snapshot == null ? null : snapshot.location().clone();
    }

    /** The world the document names, loaded or not; {@link #location} is null while it is not loaded. */
    String worldName() {
        AnchorState snapshot = anchorState;
        return snapshot == null ? "" : snapshot.worldName();
    }

    @Override
    public void teleport(Location location) {
        Objects.requireNonNull(location, "Hologram teleport requires a location.");
        World world = Objects.requireNonNull(location.getWorld(), "Hologram teleport requires a loaded world.");
        AnchorState previous = anchorState;
        anchorState = new AnchorState(world.getName(), location.getX(), location.getY(), location.getZ(),
            previous == null ? 0L : previous.generation() + 1L);
        service.persist(this);
    }

    @Override
    public List<String> lines() {
        return lineSet.lines();
    }

    @Override
    public void addLine(String line) {
        Objects.requireNonNull(line, "Hologram line may not be null.");
        mutateLines(current -> {
            List<HologramLine> next = new ArrayList<>(current);
            next.add(HologramLine.text(line));
            return next;
        });
    }

    @Override
    public void setLine(int index, String line) {
        Objects.requireNonNull(line, "Hologram line may not be null.");
        replaceLine(index, line);
    }

    @Override
    public void setLines(List<String> lines) {
        Objects.requireNonNull(lines, "Hologram lines may not be null.");
        mutateLines(ignored -> HologramDoc.textLines(lines));
    }

    @Override
    public void removeLine(int index) {
        dropLine(index);
    }

    @Override
    public void clearLines() {
        mutateLines(ignored -> List.of());
    }

    @Override
    public List<ParticleLayer> particleLayers() {
        return particleLayers;
    }

    @Override
    public void setParticleLayers(List<ParticleLayer> particleLayers) {
        this.particleLayers = ParticleLayer.copyLayers(particleLayers, "hologram");
        service.persist(this);
        service.requestDriverIntervalReconcile();
    }

    @Override
    public IconDisplayStyle style() {
        return style;
    }

    @Override
    public HologramBox box() {
        return box;
    }

    @Override
    public double yaw() {
        return yaw;
    }

    @Override
    public double pitch() {
        return pitch;
    }

    @Override
    public void setStyle(IconDisplayStyle style) {
        this.style = Objects.requireNonNull(style);
        synchronized (linesLock) {
            publishDocument(lineSet.source(), pages);
        }
        applyStyle();
        service.hologramContentChanged(this);
        service.persist(this);
    }

    @Override
    public void setBox(HologramBox box) {
        this.box = Objects.requireNonNull(box);
        if (!box.enabled()) {
            clearDecorations();
        }
        service.persist(this);
        service.requestDriverIntervalReconcile();
    }

    @Override
    public void setOrientation(double yaw, double pitch) {
        double validatedYaw = HologramDoc.requireYaw(yaw);
        double validatedPitch = HologramDoc.requirePitch(pitch);
        this.yaw = validatedYaw;
        this.pitch = validatedPitch;
        applyOrientation();
        service.persist(this);
    }

    void apply(HologramDoc doc) {
        if (!show.equals(doc.show())) {
            despawnAll();
        }
        show = doc.show();
        HologramDoc.Anchor anchor = doc.anchor();
        AnchorState previousAnchor = anchorState;
        anchorState = new AnchorState(anchor.world(), anchor.position().getX(), anchor.position().getY(),
            anchor.position().getZ(), previousAnchor == null ? 0L : previousAnchor.generation() + 1L);
        boolean styleChanged = !doc.style().equals(style) || doc.viewDistance() != viewDistance;
        boolean orientationChanged = doc.yaw() != yaw || doc.pitch() != pitch;
        style = doc.style();
        viewDistance = doc.viewDistance();
        refreshTicks = doc.refreshTicks();
        refresh = doc.refresh();
        visibilityMemos.clear();
        motionClock.reset();
        nextRefreshTick = 0L;
        box = doc.box();
        if (!box.enabled()) {
            clearDecorations();
        }
        yaw = doc.yaw();
        pitch = doc.pitch();
        particleLayers = doc.particleLayers();
        revision = doc.revision();
        actions = doc.actions();
        variants = doc.variants();
        List<VariantMatch> matches = new ArrayList<>();
        for (HologramDoc.Variant variant : variants) {
            matches.add(new VariantMatch(variant, ShowCondition.of(variant.when())));
        }
        variantMatches = List.copyOf(matches);
        hitbox = doc.hitbox();
        synchronized (linesLock) {
            publishDocument(doc.lines(), doc.pages());
        }
        if (styleChanged) {
            applyStyle();
        }
        if (orientationChanged) {
            applyOrientation();
        }
        service.hologramContentChanged(this);
    }

    double viewDistance() {
        return viewDistance;
    }

    int refreshTicks() {
        int interval = Math.min(refreshTicks, Math.min(refresh.contentInterval(refreshTicks),
            refresh.visibilityInterval(refreshTicks)));
        return refresh.motionTicks() == null ? interval : Math.min(interval, refresh.motionTicks());
    }

    boolean refreshDue(long tick) {
        if (tick < nextRefreshTick) {
            return false;
        }
        nextRefreshTick = tick + refreshTicks();
        return true;
    }

    HologramDoc toDoc(long revision) {
        AnchorState anchor = anchorState;
        List<HologramPage> currentPages = pages;
        return new HologramDoc(HologramDoc.CURRENT_SCHEMA_VERSION, revision,
            new HologramDoc.Anchor(anchor.worldName(), new Vector(anchor.x(), anchor.y(), anchor.z())),
            currentPages.isEmpty() ? lineSet.source() : List.of(), style, box, yaw, pitch, particleLayers, show,
            currentPages, actions, hitbox, viewDistance, refreshTicks, variants, refresh);
    }

    List<MenuActionData> actions() {
        return actions;
    }

    HologramDoc.Hitbox hitbox() {
        return hitboxOrDefault();
    }

    HologramDoc.Hitbox hitboxOrDefault() {
        HologramDoc.Hitbox current = hitbox;
        return current == null ? HologramDoc.Hitbox.DEFAULTS : current;
    }

    List<HologramPage> pages() {
        return pages;
    }

    /** The number of hitboxes a per-line hologram registers: one per rendered row. */
    int rowCount() {
        LineSet snapshot = lineSet;
        return snapshot.source().size();
    }

    long nextRevision() {
        long next = revision >= DocumentEnvelope.MAX_SAFE_REVISION
            ? DocumentEnvelope.MAX_SAFE_REVISION
            : revision + 1L;
        revision = next;
        return next;
    }

    /**
     * Replaces the authored lines. A paged hologram edits its first page, which is the page every
     * viewer starts on; emptying it drops the page.
     */
    private boolean mutateLines(UnaryOperator<List<HologramLine>> edit) {
        boolean changed;
        synchronized (linesLock) {
            List<HologramPage> currentPages = pages;
            if (currentPages.isEmpty()) {
                List<HologramLine> next = edit.apply(lineSet.source());
                changed = next != null;
                if (changed) {
                    publishDocument(List.copyOf(next), List.of());
                }
            } else {
                HologramPage first = currentPages.getFirst();
                List<HologramLine> next = edit.apply(first.lines());
                changed = next != null;
                if (changed) {
                    List<HologramPage> updated = new ArrayList<>(currentPages);
                    if (next.isEmpty()) {
                        updated.removeFirst();
                    } else {
                        updated.set(0, new HologramPage(first.id(), List.copyOf(next), first.show()));
                    }
                    publishDocument(List.of(), List.copyOf(updated));
                }
            }
        }
        if (!changed) {
            return false;
        }
        service.persist(this);
        service.persistentTextChanged();
        return true;
    }

    private void publishDocument(List<HologramLine> lines, List<HologramPage> nextPages) {
        pageSets.clear();
        presentations.clear();
        viewerPresentations.clear();
        visibilityMemos.clear();
        motionClock.reset();
        visiblePages.clear();
        viewerStyles.clear();
        staticSegmentsByGeneration.clear();
        pages = nextPages;
        if (nextPages.isEmpty()) {
            lineSet = buildLineSet(lines, style.scaleY());
        } else {
            LineSet first = null;
            for (HologramPage page : nextPages) {
                LineSet built = buildLineSet(page.lines(), style.scaleY());
                pageSets.put(page.id(), built);
                if (first == null) {
                    first = built;
                }
            }
            lineSet = first;
            service.forgetStalePages(id, nextPages);
        }
        dependencyMemo = null;
        objectLinesGeneration = Long.MIN_VALUE;
    }

    private LineSet buildLineSet(List<HologramLine> source, float scaleY) {
        List<String> text = new ArrayList<>(source.size());
        List<ShowCondition> conditions = new ArrayList<>(source.size());
        List<HologramLine> objects = new ArrayList<>();
        boolean conditional = false;
        boolean fastRefresh = false;
        boolean rawEntities = false;
        boolean scaledText = false;
        for (HologramLine line : source) {
            if (line.drawnAsObject()) {
                objects.add(line);
                rawEntities |= line.kind() == HologramLine.Kind.ENTITY;
                int rows = HologramLineRenderer.rows(line, scaleY);
                for (int row = 0; row < rows; row++) {
                    text.add(" ");
                    conditions.add(ShowCondition.ALWAYS);
                }
                conditional |= !line.show().isAlwaysVisible();
                scaledText |= line.isScaledText();
                fastRefresh |= line.isScaledText() && TextPipeline.requiresFastRefresh(line.text());
                continue;
            }
            text.add(line.text());
            conditions.add(line.show());
            conditional |= !line.show().isAlwaysVisible();
            fastRefresh |= TextPipeline.requiresFastRefresh(line.text());
        }
        List<String> lines = List.copyOf(text);
        return new LineSet(List.copyOf(source), lines, List.copyOf(conditions), List.copyOf(objects),
            HologramMath.classify(lines), lineGenerations.incrementAndGet(), fastRefresh, conditional, rawEntities,
            scaledText);
    }

    private boolean replaceLine(int index, String line) {
        return mutateLines(current -> {
            if (index < 0 || index >= current.size()) {
                return null;
            }
            List<HologramLine> next = new ArrayList<>(current);
            next.set(index, HologramLine.text(line));
            return next;
        });
    }

    private boolean dropLine(int index) {
        return mutateLines(current -> {
            if (index < 0 || index >= current.size()) {
                return null;
            }
            List<HologramLine> next = new ArrayList<>(current);
            next.remove(index);
            return next;
        });
    }

    void update() {
        TickAnchor anchor = tickAnchor();
        if (anchor == null) {
            despawnAll();
            return;
        }
        update(new HologramTick(), anchor);
    }

    void update(HologramTick tick) {
        TickAnchor anchor = tickAnchor();
        if (anchor == null) {
            despawnAll();
            return;
        }
        update(tick, anchor);
    }

    void update(HologramTick tick, TickAnchor tickAnchor) {
        LineSet snapshot = lineSet;
        if (!isCurrent(tickAnchor)) {
            return;
        }
        if (snapshot.lines().isEmpty() && snapshot.objects().isEmpty() && variants.isEmpty()
            || !show.isDynamic() && !show.isAlwaysVisible()) {
            despawnAll();
            return;
        }

        Location anchor = tickAnchor.location();
        anchor.setYaw((float) yaw);
        anchor.setPitch((float) pitch);
        World world = anchor.getWorld();
        if (world == null) {
            despawnAll();
            return;
        }
        reconcilePosition(tickAnchor, anchor);
        List<HologramTick.Viewer> viewers = tick.viewers(world, anchor, viewDistance);
        if (show.isDynamic() || perViewerLines(snapshot)
            || viewerSpecific(snapshot) && service.perViewerPlaceholders()) {
            updatePersonalized(world, tickAnchor, anchor, snapshot, viewers);
        } else {
            updateShared(world, tickAnchor, anchor, snapshot, viewers);
        }
        if (!personalizedDisplay) {
            reconcileDisplayBudget(anchor, snapshot, viewers);
        }
        boolean motionDue = motionClock.due(System.nanoTime() / 50_000_000L, refresh.motionTicks());
        if (motionDue) {
            updateDecorations(tickAnchor, anchor, snapshot, viewers);
        }
        emitParticles(anchor, snapshot, viewers);
        if (motionDue) {
            updateObjectLines(anchor, snapshot, viewers);
        }
    }

    /** Pages and per-line show conditions give every viewer their own line list. */
    private boolean perViewerLines(LineSet snapshot) {
        return !pages.isEmpty() || !variants.isEmpty() || snapshot.conditional();
    }

    TickAnchor tickAnchor() {
        AnchorState snapshot = anchorState;
        if (snapshot == null) {
            return null;
        }
        World world = Bukkit.getWorld(snapshot.worldName());
        if (world == null) {
            return null;
        }
        return new TickAnchor(snapshot.generation(), new Location(world, snapshot.x(), snapshot.y(), snapshot.z()));
    }

    boolean isCurrent(TickAnchor anchor) {
        AnchorState current = anchorState;
        return current != null && current.generation() == anchor.generation();
    }

    private boolean viewerSpecific(LineSet snapshot) {
        return dependencies(snapshot).viewerSpecific();
    }

    private DependencyMemo dependencies(LineSet snapshot) {
        long animationGeneration = service.animationGeneration();
        long renderGeneration = service.plugin().runtime().text().renderGeneration();
        DependencyMemo cached = dependencyMemo;
        if (cached != null && cached.lineGeneration() == snapshot.generation()
            && cached.animationGeneration() == animationGeneration
            && cached.renderGeneration() == renderGeneration) {
            return cached;
        }
        boolean dependent = false;
        for (String line : snapshot.lines()) {
            if (TextPipeline.viewerSpecific(line)
                || service.animationFramesViewerSpecific(line)) {
                dependent = true;
                break;
            }
        }
        DependencyMemo resolved = new DependencyMemo(snapshot.generation(), animationGeneration,
            renderGeneration, dependent, service.hasFastDynamicAnimationContent(snapshot.lines()),
            hasDynamicText(snapshot), service.hasAnimatedContent(snapshot.lines()));
        dependencyMemo = resolved;
        return resolved;
    }

    boolean shownTo(Player viewer) {
        return displayBudget.isShown(viewer.getUniqueId());
    }

    boolean hasSpawnedDisplay() {
        return sharedDisplay != null;
    }

    int tickAnimatedTargets() {
        if (sharedDisplay == null || !dependencies(lineSet).animated()) {
            return 0;
        }
        if (personalizedDisplay) {
            return viewerRendered.size();
        }
        return sharedFrames == null ? 1 : 0;
    }

    void despawnAll() {
        clearObjectLines();
        if (sharedDisplay == null && activeViewers.isEmpty()) {
            return;
        }
        despawnShared();
    }

    void onPlayerQuit(UUID playerId) {
        displayBudget.forget(playerId);
        untrackedViewers.remove(playerId);
        trackingChangedViewers.remove(playerId);
        SpawnedObjects objects = objectViewers.remove(playerId);
        if (objects != null) {
            objects.group().disconnected();
        }
        objectsByPage.keySet().removeIf(key -> key.endsWith("@" + playerId));
        forgetScaledText(playerId);
        invalidateViewer(playerId, false);
    }

    private void reconcilePosition(TickAnchor tickAnchor, Location anchor) {
        AppliedAnchor applied = appliedAnchor;
        if (applied != null && applied.location().getWorld() == anchor.getWorld()
            && applied.location().distanceSquared(anchor) < POSITION_EPSILON_SQUARED) {
            if (applied.generation() != tickAnchor.generation()) {
                appliedAnchor = new AppliedAnchor(tickAnchor.generation(), anchor.clone());
            }
            return;
        }

        appliedAnchor = new AppliedAnchor(tickAnchor.generation(), anchor.clone());
        TextDisplay shared = sharedDisplay;
        if (shared != null) {
            service.runEntity(shared, () -> {
                if (isCurrent(tickAnchor)) {
                    service.plugin().runtime().scheduler().teleport(shared, anchor.clone());
                }
            }, () -> clearShared(shared));
        }
    }

    private void updateShared(World world, TickAnchor tickAnchor, Location anchor, LineSet snapshot,
                              List<HologramTick.Viewer> viewers) {
        TextDisplay display = sharedDisplay;
        boolean anyInRange = anyInRange(viewers);
        if (display == null) {
            if (anyInRange) {
                spawnDisplay(world, tickAnchor, anchor, snapshot, false, viewers);
            }

            return;
        }
        if (!anyInRange) {
            despawnAll();
            return;
        }
        if (personalizedDisplay) {
            personalizedDisplay = false;
            clearDecorations();
            clearPersonalizedState();
            sharedRendered = null;
        }
        if ((snapshot.flags() & TextPipeline.HAS_FUNCTION) != 0) {
            AnimationTemplate template = sharedAnimation(snapshot);
            if (template != null) {
                sharedRendered = null;
                sharedFrames = template;
                TextDisplay target = display;
                List<Player> audience = captureViewers(viewers);
                service.runEntity(target, () -> service.animator().publish(animatorGroup,
                    HologramAnimator.SHARED_SUB,
                    new HologramAnimator.Target(target.getEntityId(), template, audience)),
                    () -> clearShared(target));
                return;
            }
        }

        service.animator().remove(animatorGroup, HologramAnimator.SHARED_SUB);
        sharedFrames = null;
        String rendered = sharedText(snapshot);
        if (rendered.equals(sharedRendered)) {
            return;
        }

        sharedRendered = rendered;
        TextDisplay target = display;
        service.runEntity(target, () -> target.setText(rendered), () -> clearShared(target));
    }

    private String sharedText(LineSet snapshot) {
        long emojiGeneration = TextPipeline.emojiGeneration();
        long renderGeneration = service.plugin().runtime().text().renderGeneration();
        SharedText cached = sharedTextCache;
        if (cached != null && cached.generation() == snapshot.generation()
            && cached.emojiGeneration() == emojiGeneration
            && cached.renderGeneration() == renderGeneration
            && (!hasDynamicText(snapshot) || refresh.contentTicks() != null && System.currentTimeMillis() < cached.refreshAfterMs())) {
            return cached.text();
        }

        String rendered = service.renderStaticLines(snapshot.lines());
        sharedTextCache = new SharedText(snapshot.generation(), emojiGeneration, renderGeneration,
            System.currentTimeMillis() + refresh.contentInterval(refreshTicks) * 50L, rendered);
        return rendered;
    }

    private AnimationTemplate sharedAnimation(LineSet snapshot) {
        long emojiGeneration = TextPipeline.emojiGeneration();
        long renderGeneration = service.plugin().runtime().text().renderGeneration();
        long animationGeneration = service.animationGeneration();
        boolean dynamic = service.hasDynamicAnimationContent(snapshot.lines());
        SharedAnimation cached = sharedAnimationCache;
        if (cached != null && cached.generation() == snapshot.generation()
            && cached.emojiGeneration() == emojiGeneration
            && cached.renderGeneration() == renderGeneration
            && cached.animationGeneration() == animationGeneration
            && (!dynamic || refresh.contentTicks() != null && System.currentTimeMillis() < cached.refreshAfterMs())) {
            return cached.template();
        }
        AnimationTemplate template = service.animator().compileTemplate(snapshot.lines(),
                line -> service.plugin().runtime().text().renderParticleText(null, line).text());
        if (template != null) {
            sharedAnimationCache = new SharedAnimation(snapshot.generation(), emojiGeneration,
                renderGeneration, animationGeneration,
                System.currentTimeMillis() + refresh.contentInterval(refreshTicks) * 50L, template);
        }
        return template;
    }

    private boolean hasDynamicText(LineSet snapshot) {
        if ((snapshot.flags() & TextPipeline.HAS_FUNCTION) == 0) {
            return false;
        }

        TextPipeline text = service.plugin().runtime().text();
        for (String line : snapshot.lines()) {
            if (TextPipeline.containsExpression(line)
                || HologramMath.containsRegisteredFunction(line, text::hasFunction)) {
                return true;
            }
        }

        return false;
    }

    boolean requiresFastRefresh() {
        if (lineSet.fastRefresh() || !particleLayers.isEmpty() || box.enabled()) {
            return true;
        }
        for (HologramDoc.Variant variant : variants) {
            HologramDoc.Presentation presentation = variant.presentation();
            if (presentation.box() != null && presentation.box().enabled()
                || presentation.particleLayers() != null && !presentation.particleLayers().isEmpty()
                || variant.when().contains("time.")) {
                return true;
            }
            if (presentation.lines() != null) {
                for (HologramLine line : presentation.lines()) {
                    if (line.isText() && TextPipeline.requiresFastRefresh(line.text())) {
                        return true;
                    }
                }
            }
        }
        return false;
    }

    private void emitParticles(Location anchor, LineSet snapshot, List<HologramTick.Viewer> viewers) {
        if (particleLayers.isEmpty() && variants.isEmpty() || sharedDisplay == null || viewers.isEmpty()) {
            return;
        }
        List<String> authored = snapshot.lines();
        for (HologramTick.Viewer viewer : viewers) {
            Player player = viewer.player();
            UUID playerId = viewer.id();
            service.runViewerWork(player, playerId, particlesWorkKey,
                () -> emitParticlesFor(player, anchor, authored));
        }
    }

    private void emitParticlesFor(Player viewer, Location anchor, List<String> authored) {
        if (!viewer.isOnline() || !show.matches(service.plugin(), viewer)) {
            return;
        }
        ResolvedPresentation presentation = selectPresentation(viewer);
        if (presentation.lines() == EMPTY_LINES) {
            return;
        }
        authored = presentation.lines().lines();
        Location viewerLocation = viewer.getLocation();
        if (!displayBudget.isShown(viewer.getUniqueId()) || viewerLocation.getWorld() != anchor.getWorld()
            || service.plugin().runtime().governor().tier(viewer, VisibilityGovernor.Surface.HOLOGRAM, viewerLocation.distanceSquared(anchor))
                != VisibilityGovernor.Tier.FULL) {
            return;
        }
        long tick = System.currentTimeMillis() / 50L;
        List<ParticleLayer> layers = presentation.particles();
        boolean due = false;
        for (ParticleLayer layer : layers) {
            if (service.plugin().runtime().particles().isDue(viewer, this, layer, tick)) {
                due = true;
                break;
            }
        }
        if (!due) {
            return;
        }
        String source = String.join("\n", authored);
        ParticleText.Rendered rendered = service.plugin().runtime().text().renderLegacyParticleText(viewer, source);
        ParticleFrame frame = particleFrame(viewer, anchor, presentation.style());
        for (ParticleLayer layer : layers) {
            if (!service.plugin().runtime().particles().isDue(viewer, this, layer, tick)) {
                continue;
            }
            List<ParticleRect> targets = particleTargets(layer, rendered, presentation.style());
            if (!layer.target().scope().equals("local") && targets.isEmpty()) {
                continue;
            }
            service.plugin().runtime().particles().emit(viewer, this, frame, layer, targets, tick);
        }
    }

    private List<ParticleRect> particleTargets(ParticleLayer layer, ParticleText.Rendered rendered, IconDisplayStyle style) {
        ParticleTextLayout.TextStyle textStyle = new ParticleTextLayout.TextStyle(style.lineWidth(), style.textAlignment());
        List<ParticleRect> targets = switch (layer.target().scope()) {
            case "projection", "text" -> List.of(ParticleTextLayout.styledTextBounds(rendered.text(), 1D, textStyle));
            case "line" -> {
                List<ParticleRect> lines = ParticleTextLayout.styledLineBounds(rendered.text(), 1D, textStyle);
                int index = layer.target().line() - 1;
                yield index < lines.size() ? List.of(lines.get(index)) : List.of();
            }
            case "span" -> {
                boolean perLetter = layer.geometry().type().equals("letterBounds")
                    || layer.geometry().type().equals("glyphOutline")
                    || layer.geometry().type().equals("glyphFill");
                yield ParticleTextLayout.styledBounds(rendered, layer.target().name(), 1D, perLetter, textStyle);
            }
            default -> List.of();
        };
        Vector3f scale = new Vector3f(style.scaleX(), style.scaleY(), style.scaleZ());
        double verticalOffset = ParticleTextLayout.styledTextBounds(rendered.text(), 1D, textStyle).height() / 2D;
        List<ParticleRect> transformed = new ArrayList<>(targets.size());
        for (ParticleRect target : targets) {
            transformed.add(new ParticleRect(target.centerX() * scale.getX(), (target.centerY() + verticalOffset) * scale.getY(),
                target.centerZ() * scale.getZ(), Math.min(256D, target.width() * scale.getX()),
                Math.min(256D, target.height() * scale.getY()), Math.min(256D, target.depth() * scale.getZ())));
        }
        return transformed;
    }

    private ParticleFrame particleFrame(Player viewer, Location anchor, IconDisplayStyle style) {
        return TextDisplayStyle.particleFrame(anchor, viewer.getEyeLocation(),
            HologramPresentation.identity(), style.billboard());
    }

    private void spawnDisplay(World world, TickAnchor tickAnchor, Location anchor, LineSet snapshot,
                              boolean personalized, List<HologramTick.Viewer> viewers) {
        if (!isChunkLoaded(world, anchor)) {
            return;
        }
        if (!sharedSpawning.compareAndSet(false, true)) {
            return;
        }

        String rendered = personalized ? "" : sharedText(snapshot);
        boolean scheduled = service.plugin().runtime().scheduler().runAt(anchor, () -> {
            try {
                if (!service.isActive(this) || !service.plugin().runtime().cfg().holograms().enabled()
                    || !isCurrent(tickAnchor)) {
                    return;
                }

                Consumer<TextDisplay> configurer = spawned -> {
                    service.configureDisplay(spawned, style.seeThrough(), Display.Billboard.valueOf(style.billboard().name()));
                    service.trackDisplay(spawned, (player, tracked) -> trackingChanged(spawned, player, tracked));
                    configureStyle(spawned);
                    DisplayVisibility.hideByDefault(spawned);
                    spawned.setText(rendered);
                };
                TextDisplay spawned = world.spawn(anchor, TextDisplay.class, configurer);
                if (!service.isActive(this) || !service.plugin().runtime().cfg().holograms().enabled()
                    || !isCurrent(tickAnchor)) {
                    service.despawnEntity(spawned, anchor);
                    return;
                }

                sharedDisplay = spawned;
                sharedEntityId = spawned.getEntityId();
                personalizedDisplay = personalized;
                sharedRendered = rendered;
                if (!service.isActive(this) || !service.plugin().runtime().cfg().holograms().enabled()
                    || !isCurrent(tickAnchor)) {
                    clearShared(spawned);
                    service.despawnEntity(spawned, anchor);
                    return;
                }
                if (!personalized) {
                    reconcileDisplayBudget(anchor, snapshot, viewers);
                }
                if (personalized) {
                    refreshPersonalizedViewers(spawned.getEntityId(), snapshot, viewers, 1L);
                } else {
                    publishSpawnedSharedAnimation(spawned, snapshot, viewers);
                }
            } catch (RuntimeException failure) {
                Gloss.logExceptionStackThrottled(false, "persistent-hologram-spawn", failure,
                    "Failed to spawn hologram %s.", id);
            } finally {
                sharedSpawning.set(false);
            }
        });
        if (!scheduled) {
            sharedSpawning.set(false);
        }
    }

    private void publishSpawnedSharedAnimation(TextDisplay spawned, LineSet snapshot,
                                               List<HologramTick.Viewer> viewers) {
        if ((snapshot.flags() & TextPipeline.HAS_FUNCTION) == 0) {
            return;
        }
        AnimationTemplate template = sharedAnimation(snapshot);
        if (template == null) {
            return;
        }

        sharedRendered = null;
        sharedFrames = template;
        service.animator().publish(animatorGroup, HologramAnimator.SHARED_SUB,
            new HologramAnimator.Target(spawned.getEntityId(), template, captureViewers(viewers)));
    }

    private void updatePersonalized(World world, TickAnchor tickAnchor, Location anchor, LineSet snapshot,
                                    List<HologramTick.Viewer> viewers) {
        if (viewers.isEmpty()) {
            despawnAll();
            return;
        }
        TextDisplay display = sharedDisplay;
        if (display == null) {
            spawnDisplay(world, tickAnchor, anchor, snapshot, true, viewers);
            return;
        }

        long delayTicks = 0L;
        if (!personalizedDisplay) {
            personalizedDisplay = true;
            clearDecorations();
            sharedFrames = null;
            service.animator().removeGroup(animatorGroup);
            clearPersonalizedState();
            sharedRendered = "";
            TextDisplay target = display;
            service.runEntity(target, () -> target.setText(""), () -> clearShared(target));
            delayTicks = 1L;
        }
        refreshPersonalizedViewers(sharedEntityId, snapshot, viewers, delayTicks);
    }

    private void refreshPersonalizedViewers(int entityId, LineSet snapshot,
                                            List<HologramTick.Viewer> viewers, long delayTicks) {
        Set<UUID> current = new HashSet<>(viewers.size());
        for (HologramTick.Viewer viewer : viewers) {
            current.add(viewer.id());
            activeViewers.put(viewer.id(), viewer.player());
            refreshViewerText(viewer.id(), viewer.player(), entityId, snapshot,
                delayTicks);
        }
        displayBudget.retain(current);
        for (UUID viewerId : activeViewers.keySet()) {
            if (!current.contains(viewerId)) {
                invalidateViewer(viewerId, true);
            }
        }
    }

    void invalidateTrackingFor(Player player, boolean clearClientText) {
        untrackedViewers.remove(player.getUniqueId());
        trackingChangedViewers.remove(player.getUniqueId());
        if (personalizedDisplay) {
            invalidateViewer(player.getUniqueId(), clearClientText);
        }
    }

    private void trackingChanged(TextDisplay expected, Player player, boolean tracked) {
        if (sharedDisplay != expected) {
            return;
        }
        UUID viewerId = player.getUniqueId();
        if (tracked) {
            untrackedViewers.remove(viewerId);
        } else {
            untrackedViewers.add(viewerId);
        }
        trackingChangedViewers.add(viewerId);
        if (personalizedDisplay) {
            invalidateViewer(viewerId, false);
        }
    }

    /**
     * Only the viewers whose client-side tracking of the display actually changed need their memo
     * dropped. The packet listener reports every spawn and destroy per viewer, so a chunk crossing
     * that did not re-track this display is nothing to react to.
     */
    void refreshTrackingFor(Player player) {
        if (!personalizedDisplay || trackingChangedViewers.isEmpty()) {
            return;
        }
        UUID viewerId = player.getUniqueId();
        if (!trackingChangedViewers.remove(viewerId) || !activeViewers.containsKey(viewerId)) {
            return;
        }

        int entityId = sharedEntityId;
        shownViewers.remove(viewerId);
        visibilityMemos.remove(viewerId);
        viewerStyles.remove(viewerId);
        viewerPresentations.remove(viewerId);
        visiblePages.remove(viewerId);
        viewerRendered.remove(viewerId);
        viewerAnimations.remove(viewerId);
        service.animator().remove(animatorGroup, viewerId.toString());
        service.animator().discardText(viewerId, entityId);
    }

    int activeViewerCount() {
        return activeViewers.size();
    }

    private void refreshViewerText(UUID viewerId, Player player, int entityId, LineSet snapshot,
                                   long delayTicks) {
        if (viewerTextFresh(viewerId, snapshot, System.currentTimeMillis())) {
            return;
        }
        service.runViewerWork(player, viewerId, id,
            () -> refreshViewerTextOnOwner(viewerId, player, entityId, snapshot), delayTicks);
    }

    private void refreshViewerTextOnOwner(UUID viewerId, Player player, int entityId,
                                          LineSet snapshot) {
        if (!player.isOnline()) {
            return;
        }
        if (!personalizedDisplay || activeViewers.get(viewerId) != player || sharedEntityId != entityId) {
            return;
        }
        ResolvedPresentation presentation = selectPresentation(player);
        snapshot = presentation.lines();
        TextDisplay expectedDisplay = sharedDisplay;
        Boolean visible = refreshShow(player, viewerId, expectedDisplay, snapshot);
        if (visible == null) {
            return;
        }
        if (!visible || untrackedViewers.contains(viewerId)) {
            viewerRendered.remove(viewerId);
            viewerAnimations.remove(viewerId);
            service.animator().remove(animatorGroup, viewerId.toString());
            service.animator().discardText(viewerId, entityId);
            return;
        }
        applyViewerStyle(player, entityId, presentation.style());
        if ((snapshot.flags() & TextPipeline.HAS_FUNCTION) != 0) {
            long nowMs = System.currentTimeMillis();
            if (viewerAnimationFresh(viewerId, snapshot, nowMs)) {
                return;
            }
            long emojiGeneration = TextPipeline.emojiGeneration();
            long renderGeneration = service.plugin().runtime().text().renderGeneration();
            long animationGeneration = service.animationGeneration();
            AnimationTemplate template = service.animator().compileTemplate(visibleTextLines(player, snapshot),
                line -> service.plugin().runtime().text().renderParticleText(player, line).text());
            if (template != null) {
                long intervalMs = viewerRefreshIntervalMs(snapshot);
                viewerAnimations.put(viewerId, new ViewerAnimation(snapshot.generation(),
                    emojiGeneration, renderGeneration, animationGeneration, nowMs + intervalMs, template));
                viewerRendered.remove(viewerId);
                service.animator().discardText(viewerId, entityId);
                service.animator().publish(animatorGroup,
                    viewerId.toString(),
                    new HologramAnimator.Target(entityId, template, List.of(player)));
                return;
            }
        }

        viewerAnimations.remove(viewerId);
        service.animator().remove(animatorGroup, viewerId.toString());
        long nowMs = System.currentTimeMillis();
        ViewerRender cached = viewerRendered.get(viewerId);
        if (viewerRenderFresh(cached, snapshot, nowMs)) {
            return;
        }

        String rendered = composeViewerText(player, snapshot);
        ViewerRender next = new ViewerRender(snapshot.generation(), TextPipeline.emojiGeneration(),
            service.plugin().runtime().text().renderGeneration(), nowMs + viewerRefreshIntervalMs(snapshot), rendered);
        viewerRendered.put(viewerId, next);
        if (cached != null && rendered.equals(cached.text())) {
            return;
        }

        service.animator().sendText(player, viewerId, entityId, rendered);
    }

    private long viewerRefreshIntervalMs(LineSet snapshot) {
        int fallback = dependencies(snapshot).fastDynamic() ? 1 : refreshTicks;
        int interval = refresh.contentInterval(fallback);
        if (snapshot.conditional()) {
            interval = Math.min(interval, refresh.visibilityInterval(fallback));
        }
        return interval * 50L;
    }

    private void reconcileDisplayBudget(Location anchor, LineSet snapshot, List<HologramTick.Viewer> viewers) {
        TextDisplay expected = sharedDisplay;
        if (expected == null) {
            return;
        }
        Set<UUID> current = new HashSet<>(viewers.size());
        for (HologramTick.Viewer viewer : viewers) {
            current.add(viewer.id());
            service.runViewerWork(viewer.player(), viewer.id(), admissionWorkKey, () -> {
                Player player = viewer.player();
                if (!player.isOnline() || sharedDisplay != expected || lineSet != snapshot) {
                    return;
                }
                LineSet lines = personalizedDisplay ? selectPresentation(player).lines() : snapshot;
                boolean visible = updateDisplayBudget(player, expected, anchor,
                    lines != EMPTY_LINES && show.matches(service.plugin(), player));
                shownViewers.put(viewer.id(), visible);
            });
        }
        displayBudget.retain(current);
    }

    private boolean updateDisplayBudget(Player player, TextDisplay display, Location anchor, boolean eligible) {
        Location viewerLocation = player.getLocation();
        BedrockPolicy policy = BedrockPolicy.of(service.plugin());
        boolean visible = eligible && viewerLocation.getWorld() == anchor.getWorld()
            && viewerLocation.distanceSquared(anchor) <= viewDistance * viewDistance
            && (policy == null || !policy.hides(BedrockSurface.HOLOGRAM, player))
            && service.plugin().runtime().governor().tier(player, VisibilityGovernor.Surface.HOLOGRAM,
                viewerLocation.distanceSquared(anchor)) != VisibilityGovernor.Tier.CULLED;
        if (visible) {
            return displayBudget.show(player, List.of(display));
        }
        displayBudget.hide(player);
        return false;
    }

    private Boolean refreshShow(Player player, UUID viewerId, TextDisplay expectedDisplay, LineSet snapshot) {
        ShowCondition condition = show;
        boolean visible = snapshot != EMPTY_LINES && conditionVisible(player, snapshot, condition);
        if (sharedDisplay != expectedDisplay || expectedDisplay == null || !isCurrentSet(snapshot)
            || show != condition || !personalizedDisplay || activeViewers.get(viewerId) != player) {
            return null;
        }
        Location anchor = location();
        visible = anchor != null && updateDisplayBudget(player, expectedDisplay, anchor, visible);
        shownViewers.put(viewerId, visible);
        return visible;
    }

    private boolean conditionVisible(Player viewer, LineSet snapshot, ShowCondition condition) {
        Integer interval = refresh.visibilityTicks();
        if (interval == null) {
            return condition.matches(service.plugin(), viewer);
        }
        UUID viewerId = viewer.getUniqueId();
        long tick = System.nanoTime() / 50_000_000L;
        VisibilityMemo memo = visibilityMemos.get(viewerId);
        if (memo != null && memo.condition() == condition && memo.generation() == snapshot.generation()
            && tick < memo.nextTick()) {
            return memo.visible();
        }
        boolean visible = condition.matches(service.plugin(), viewer);
        visibilityMemos.put(viewerId, new VisibilityMemo(condition, snapshot.generation(), tick + interval, visible));
        return visible;
    }

    private boolean viewerAnimationFresh(UUID viewerId, LineSet snapshot, long nowMs) {
        ViewerAnimation cached = viewerAnimations.get(viewerId);
        return cached != null && cached.lineGeneration() == snapshot.generation()
            && cached.emojiGeneration() == TextPipeline.emojiGeneration()
            && cached.renderGeneration() == service.plugin().runtime().text().renderGeneration()
            && cached.animationGeneration() == service.animationGeneration()
            && nowMs < cached.refreshAfterMs();
    }

    /**
     * Both per-viewer memos, so the fast driver (a box or particles pins it to 20 Hz) does not
     * re-render viewer-dependent text ten times per configured refresh only to discard the result.
     * A dynamic show condition still has to be evaluated every pass.
     */
    private boolean viewerTextFresh(UUID viewerId, LineSet snapshot, long nowMs) {
        return !show.isDynamic()
            && (viewerAnimationFresh(viewerId, snapshot, nowMs)
            || viewerRenderFresh(viewerRendered.get(viewerId), snapshot, nowMs));
    }

    private boolean viewerRenderFresh(ViewerRender cached, LineSet snapshot, long nowMs) {
        return !snapshot.fastRefresh() && !dependencies(snapshot).dynamicText()
            && cached != null && cached.lineGeneration() == snapshot.generation()
            && cached.emojiGeneration() == TextPipeline.emojiGeneration()
            && cached.renderGeneration() == service.plugin().runtime().text().renderGeneration()
            && nowMs < cached.refreshAfterMs();
    }

    private List<String> visibleTextLines(Player viewer, LineSet snapshot) {
        if (!snapshot.conditional()) {
            return snapshot.lines();
        }
        List<String> visible = new ArrayList<>(snapshot.lines().size());
        for (int index = 0; index < snapshot.lines().size(); index++) {
            String line = snapshot.lines().get(index);
            if (snapshot.conditions().get(index).matches(service.plugin(), viewer)) {
                visible.add(line);
            } else if (!snapshot.objects().isEmpty()) {
                visible.add(" " + "\n ".repeat(line.split("\n", -1).length - 1));
            }
        }
        return visible;
    }

    private String composeViewerText(Player player, LineSet snapshot) {
        String[] segments = staticSegments(snapshot);
        List<String> values = snapshot.lines();
        List<ShowCondition> conditions = snapshot.conditions();
        TextPipeline text = service.plugin().runtime().text();
        List<String> rendered = new ArrayList<>(values.size());
        for (int index = 0; index < values.size(); index++) {
            ShowCondition condition = conditions.get(index);
            if (!condition.isAlwaysVisible() && !condition.matches(service.plugin(), player)) {
                if (!snapshot.objects().isEmpty()) {
                    rendered.add(" " + "\n ".repeat(values.get(index).split("\n", -1).length - 1));
                }
                continue;
            }
            String cached = segments[index];
            rendered.add(cached != null ? cached : text.render(player, values.get(index)));
        }

        return String.join("\n", rendered);
    }

    private String[] staticSegments(LineSet snapshot) {
        long emojiGeneration = TextPipeline.emojiGeneration();
        long renderGeneration = service.plugin().runtime().text().renderGeneration();
        StaticSegments cached = staticSegmentsByGeneration.get(snapshot.generation());
        if (cached != null && cached.emojiGeneration() == emojiGeneration
            && cached.renderGeneration() == renderGeneration) {
            return cached.segments();
        }

        List<String> values = snapshot.lines();
        String[] segments = new String[values.size()];
        TextPipeline text = service.plugin().runtime().text();
        for (int index = 0; index < values.size(); index++) {
            String line = values.get(index);
            if (TextPipeline.viewerDependent(line)) {
                continue;
            }

            segments[index] = text.renderStatic(line);
        }

        staticSegmentsByGeneration.put(snapshot.generation(), new StaticSegments(snapshot.generation(),
            emojiGeneration, renderGeneration, segments));
        return segments;
    }

    private void updateDecorations(TickAnchor tickAnchor, Location anchor, LineSet snapshot,
                                   List<HologramTick.Viewer> viewers) {
        TextDisplay expected = sharedDisplay;
        if (!box.enabled() && variants.isEmpty() || expected == null) {
            clearDecorations();
            return;
        }
        Set<UUID> current = new HashSet<>(viewers.size());
        for (HologramTick.Viewer viewer : viewers) {
            current.add(viewer.id());
        }
        synchronized (decorationLock) {
            for (UUID viewerId : decorationViewers.keySet()) {
                if (!current.contains(viewerId)) {
                    removeViewerDecoration(viewerId);
                }
            }
            if (!personalizedDisplay) {
                if (sharedDisplay != expected || !isCurrent(tickAnchor) || lineSet != snapshot || !box.enabled()) {
                    return;
                }
                if (sharedDecoration == null) {
                    sharedDecoration = new TextDisplayDecoration(new TextDisplayDecoration.Options(service, () -> {}, () -> VisibilityGovernor.Surface.HOLOGRAM));
                }
                TextFrameSource frames = sharedFrames;
                String text = frames == null ? sharedRendered : frames.compose(System.currentTimeMillis());
                sharedDecoration.update(new TextDisplayDecoration.Update(anchor, HologramPresentation.identity(),
                    style, box, text == null ? "" : text, 0));
                for (HologramTick.Viewer viewer : viewers) {
                    decorationViewers.put(viewer.id(), viewer.player());
                    sharedDecoration.setVisible(viewer.player(), displayBudget.isShown(viewer.id()));
                }
                return;
            }
        }
        for (HologramTick.Viewer viewer : viewers) {
            Player player = viewer.player();
            service.runViewerWork(player, viewer.id(), boxWorkKey,
                () -> updateViewerDecoration(player, expected, tickAnchor, anchor, snapshot));
        }
    }

    private void updateViewerDecoration(Player player, TextDisplay expected, TickAnchor tickAnchor,
                                        Location anchor, LineSet snapshot) {
        UUID viewerId = player.getUniqueId();
        if (!player.isOnline() || activeViewers.get(viewerId) != player) {
            return;
        }
        ResolvedPresentation presentation = selectPresentation(player);
        boolean visible = displayBudget.isShown(viewerId) && presentation.lines() != EMPTY_LINES && presentation.box().enabled()
            && show.matches(service.plugin(), player);
        synchronized (decorationLock) {
            if (sharedDisplay != expected || !personalizedDisplay || activeViewers.get(viewerId) != player
                || lineSet != snapshot || !isCurrent(tickAnchor)
                || untrackedViewers.contains(viewerId)) {
                return;
            }
            if (!visible) {
                removeViewerDecoration(viewerId);
                return;
            }
            ViewerAnimation animation = viewerAnimations.get(viewerId);
            ViewerRender render = animation == null ? viewerRendered.get(viewerId) : null;
            String text = animation == null
                ? (render == null ? null : render.text())
                : animation.template().compose(System.currentTimeMillis());
            if (text == null) {
                return;
            }
            TextDisplayDecoration decoration = viewerDecorations.computeIfAbsent(viewerId,
                ignored -> new TextDisplayDecoration(new TextDisplayDecoration.Options(service, () -> {}, () -> VisibilityGovernor.Surface.HOLOGRAM)));
            decorationViewers.put(viewerId, player);
            decoration.update(new TextDisplayDecoration.Update(anchor, HologramPresentation.identity(),
                presentation.style(), presentation.box(), text, 0));
            decoration.setVisible(player, true);
        }
    }

    private void removeViewerDecoration(UUID viewerId) {
        synchronized (decorationLock) {
            Player viewer = decorationViewers.remove(viewerId);
            TextDisplayDecoration decoration = viewerDecorations.remove(viewerId);
            if (decoration != null) {
                decoration.destroy(decorationAnchor());
            }
            TextDisplayDecoration shared = sharedDecoration;
            if (shared != null && viewer != null) {
                shared.setVisible(viewer, false);
            }
        }
    }

    private void clearDecorations() {
        synchronized (decorationLock) {
            Location anchor = decorationAnchor();
            TextDisplayDecoration shared = sharedDecoration;
            sharedDecoration = null;
            if (shared != null) {
                shared.destroy(anchor);
            }
            for (TextDisplayDecoration decoration : viewerDecorations.values()) {
                decoration.destroy(anchor);
            }
            viewerDecorations.clear();
            decorationViewers.clear();
        }
    }

    private Location decorationAnchor() {
        AppliedAnchor applied = appliedAnchor;
        return applied == null ? null : applied.location().clone();
    }

    private void despawnShared() {
        TextDisplay display = sharedDisplay;
        displayBudget.clear();
        service.animator().removeGroup(animatorGroup);
        clearPersonalizedState();
        sharedDisplay = null;
        untrackedViewers.clear();
        trackingChangedViewers.clear();
        clearDecorations();
        sharedFrames = null;
        sharedEntityId = 0;
        personalizedDisplay = false;
        sharedRendered = null;
        if (display == null) {
            return;
        }

        service.despawnEntity(display, location());
    }

    private void applyStyle() {
        TextDisplay shared = sharedDisplay;
        if (shared != null) {
            service.runEntity(shared, () -> configureStyle(shared), () -> clearShared(shared));
        }
    }

    private void configureStyle(TextDisplay display) {
        IconDisplayStyle current = style;
        TextDisplayStyle.apply(display, current);
        display.setViewRange(HologramMath.viewRangeMultiplier(viewDistance));
        display.setTransformation(TextDisplayStyle.transform(HologramPresentation.identity(), current));
        display.setTextOpacity(TextDisplayStyle.opacity(HologramPresentation.identity(), current));
    }

    private void applyOrientation() {
        float entityYaw = (float) yaw;
        float entityPitch = (float) pitch;
        TextDisplay shared = sharedDisplay;
        if (shared != null) {
            service.runEntity(shared, () -> shared.setRotation(entityYaw, entityPitch),
                () -> clearShared(shared));
        }
    }

    private List<Player> captureViewers(List<HologramTick.Viewer> viewers) {
        BedrockPolicy policy = BedrockPolicy.of(service.plugin());
        List<Player> captured = new ArrayList<>(viewers.size());
        for (HologramTick.Viewer viewer : viewers) {
            if (policy != null && policy.hides(BedrockSurface.HOLOGRAM, viewer.player())) {
                continue;
            }
            if (displayBudget.isShown(viewer.id())) {
                captured.add(viewer.player());
            }
        }

        return List.copyOf(captured);
    }

    private boolean anyInRange(List<HologramTick.Viewer> viewers) {
        return !viewers.isEmpty();
    }

    private void clearShared(TextDisplay display) {
        if (sharedDisplay != display) {
            return;
        }
        displayBudget.clear();
        service.animator().removeGroup(animatorGroup);
        clearPersonalizedState();
        sharedDisplay = null;
        untrackedViewers.clear();
        trackingChangedViewers.clear();
        clearDecorations();
        sharedFrames = null;
        sharedEntityId = 0;
        personalizedDisplay = false;
        sharedRendered = null;
    }

    private void invalidateViewer(UUID viewerId, boolean clearClientText) {
        Player viewer = activeViewers.remove(viewerId);
        removeViewerDecoration(viewerId);
        shownViewers.remove(viewerId);
        visibilityMemos.remove(viewerId);
        viewerStyles.remove(viewerId);
        viewerPresentations.remove(viewerId);
        visiblePages.remove(viewerId);
        viewerRendered.remove(viewerId);
        viewerAnimations.remove(viewerId);
        service.animator().remove(animatorGroup, viewerId.toString());
        int entityId = sharedEntityId;
        service.animator().discardText(viewerId, entityId);
        if (!clearClientText || viewer == null) {
            return;
        }

        service.runViewerWork(viewer, viewerId, id, () -> {
            if (personalizedDisplay && sharedEntityId == entityId && !activeViewers.containsKey(viewerId)) {
                TextDisplay display = sharedDisplay;
                if (!show.isAlwaysVisible() && display != null) {
                    displayBudget.hide(viewer);
                }
                service.animator().sendText(viewer, viewerId, entityId, "");
            }
        });
    }

    private void clearPersonalizedState() {
        int entityId = sharedEntityId;
        for (UUID viewerId : activeViewers.keySet()) {
            service.animator().remove(animatorGroup, viewerId.toString());
            service.animator().discardText(viewerId, entityId);
        }
        activeViewers.clear();
        shownViewers.clear();
        visibilityMemos.clear();
        viewerPresentations.clear();
        visiblePages.clear();
        viewerStyles.clear();
        viewerRendered.clear();
        viewerAnimations.clear();
    }

    private static boolean isChunkLoaded(World world, Location anchor) {
        return world.isChunkLoaded(anchor.getBlockX() >> 4, anchor.getBlockZ() >> 4);
    }

    private boolean isCurrentSet(LineSet snapshot) {
        if (snapshot == EMPTY_LINES || snapshot == lineSet) {
            return true;
        }
        for (ResolvedPresentation presentation : presentations.values()) {
            if (presentation.lines() == snapshot) {
                return true;
            }
        }
        for (LineSet candidate : pageSets.values()) {
            if (candidate == snapshot) {
                return true;
            }
        }
        return false;
    }

    /** The line list this viewer reads: their page when the hologram is paged, the document otherwise. */
    List<HologramPage> visiblePages(UUID viewerId) {
        List<HologramPage> cached = visiblePages.get(viewerId);
        if (cached != null) {
            return cached;
        }
        List<HologramPage> available = new ArrayList<>();
        for (HologramPage page : pages) {
            if (page.show().isAlwaysVisible()) {
                available.add(page);
            }
        }
        return List.copyOf(available);
    }

    private ResolvedPresentation selectPresentation(Player viewer) {
        long tick = System.currentTimeMillis() / 50L;
        LineSet selected = lineSet;
        long generation = selected.generation();
        String requested = service.viewerPage(id, viewer.getUniqueId());
        PresentationMemo memo = viewerPresentations.get(viewer.getUniqueId());
        if (memo != null && tick >= memo.tick() && tick < memo.tick() + refresh.visibilityInterval(1)
            && memo.generation() == generation
            && Objects.equals(memo.page(), requested)) {
            return memo.presentation();
        }
        String page = "";
        if (!pages.isEmpty()) {
            HologramPage chosen = null;
            List<HologramPage> available = new ArrayList<>();
            for (HologramPage candidate : pages) {
                if (candidate.show().matches(service.plugin(), viewer)) {
                    available.add(candidate);
                }
            }
            visiblePages.put(viewer.getUniqueId(), List.copyOf(available));
            for (HologramPage candidate : available) {
                if (chosen == null || candidate.id().equals(requested)) {
                    chosen = candidate;
                    if (candidate.id().equals(requested)) {
                        break;
                    }
                }
            }
            if (chosen == null) {
                ResolvedPresentation hidden = new ResolvedPresentation("hidden", EMPTY_LINES, style, box, List.of());
                viewerPresentations.put(viewer.getUniqueId(), new PresentationMemo(tick, generation, requested, hidden));
                return hidden;
            }
            page = chosen.id();
            selected = pageSets.get(page);
        }
        HologramDoc.Variant variant = null;
        for (VariantMatch match : variantMatches) {
            if (match.condition().matches(service.plugin(), viewer)) {
                variant = match.variant();
                break;
            }
        }
        String key = generation + "/" + page + "/" + (variant == null ? "" : variant.id());
        ResolvedPresentation cached = presentations.get(key);
        if (cached != null) {
            viewerPresentations.put(viewer.getUniqueId(), new PresentationMemo(tick, generation, requested, cached));
            return cached;
        }
        HologramDoc.Presentation override = variant == null ? null : variant.presentation();
        IconDisplayStyle resolvedStyle = override == null || override.style() == null ? style : override.style();
        HologramBox resolvedBox = override == null || override.box() == null ? box : override.box();
        List<ParticleLayer> resolvedParticles = override == null || override.particleLayers() == null
            ? particleLayers : override.particleLayers();
        if (override != null && (override.lines() != null || !resolvedStyle.equals(style))) {
            selected = buildLineSet(override.lines() == null ? selected.source() : override.lines(), resolvedStyle.scaleY());
        }
        ResolvedPresentation created = new ResolvedPresentation(key, selected, resolvedStyle, resolvedBox, resolvedParticles);
        ResolvedPresentation raced = presentations.putIfAbsent(key, created);
        ResolvedPresentation result = raced == null ? created : raced;
        viewerPresentations.put(viewer.getUniqueId(), new PresentationMemo(tick, generation, requested, result));
        return result;
    }

    private void applyViewerStyle(Player viewer, int entityId, IconDisplayStyle selected) {
        if (variants.isEmpty() || selected.equals(viewerStyles.get(viewer.getUniqueId()))) {
            return;
        }
        if (selected.equals(style) && !viewerStyles.containsKey(viewer.getUniqueId())) {
            viewerStyles.put(viewer.getUniqueId(), selected);
            return;
        }
        DisplayEntity metadata = new DisplayEntity(entityId, new UUID(0, 0), EntityTypes.TEXT_DISPLAY)
            .displayKind(DisplayEntity.DisplayKind.TEXT);
        TextDisplayStyle.apply(metadata, selected);
        metadata.scale(new Vector3f(selected.scaleX(), selected.scaleY(), selected.scaleZ()));
        metadata.viewRange(HologramMath.viewRangeMultiplier(viewDistance));
        PacketUtils.send(viewer, List.of(metadata.metadataPacket(
            DisplayEntity.MetadataIndex.ENTITY_FLAGS, DisplayEntity.MetadataIndex.SCALE,
            DisplayEntity.MetadataIndex.BILLBOARD, DisplayEntity.MetadataIndex.BRIGHTNESS,
            DisplayEntity.MetadataIndex.VIEW_RANGE, DisplayEntity.MetadataIndex.SHADOW_RADIUS,
            DisplayEntity.MetadataIndex.SHADOW_STRENGTH, DisplayEntity.MetadataIndex.WIDTH,
            DisplayEntity.MetadataIndex.HEIGHT, DisplayEntity.MetadataIndex.GLOW_COLOR_OVERRIDE,
            DisplayEntity.MetadataIndex.CONTENT_STYLE, DisplayEntity.MetadataIndex.TEXT_BACKGROUND,
            DisplayEntity.MetadataIndex.TEXT_OPACITY, DisplayEntity.MetadataIndex.TEXT_FLAGS)));
        viewerStyles.put(viewer.getUniqueId(), selected);
    }

    private void updateObjectLines(Location anchor, LineSet snapshot, List<HologramTick.Viewer> viewers) {
        if (!hasObjectLines()) {
            if (!objectsByPage.isEmpty()) {
                clearObjectLines();
            }
            return;
        }
        rebuildObjectLines(anchor, snapshot);
        Set<UUID> present = new HashSet<>(viewers.size() * 2);
        for (HologramTick.Viewer viewer : viewers) {
            present.add(viewer.id());
            service.runViewerWork(viewer.player(), viewer.id(), id + "#objects",
                () -> spawnObjectLines(viewer.id(), viewer.player()));
        }
        for (UUID viewerId : List.copyOf(objectViewers.keySet())) {
            if (!present.contains(viewerId)) {
                despawnObjectLines(viewerId, null);
            }
        }
    }

    private boolean hasObjectLines() {
        if (!variants.isEmpty() || !lineSet.objects().isEmpty()) {
            return true;
        }
        for (LineSet candidate : pageSets.values()) {
            if (!candidate.objects().isEmpty()) {
                return true;
            }
        }
        return false;
    }

    private void rebuildObjectLines(Location anchor, LineSet snapshot) {
        Location applied = objectAnchor;
        boolean moved = applied == null || applied.getWorld() != anchor.getWorld()
            || applied.distanceSquared(anchor) > POSITION_EPSILON_SQUARED;
        if (!moved && objectLinesGeneration == snapshot.generation()) {
            return;
        }
        clearObjectLines();
        objectAnchor = anchor.clone();
        objectLinesGeneration = snapshot.generation();
    }

    private List<HologramLineRenderer.ObjectLine> buildObjectLines(LineSet set, Location anchor, IconDisplayStyle style) {
        if (set.objects().isEmpty()) {
            return List.of();
        }
        return HologramLineRenderer.build(service.plugin(), id, set.source(), anchor, style);
    }

    private void spawnObjectLines(UUID viewerId, Player player) {
        if (!player.isOnline() || !service.isActive(this) || !service.plugin().runtime().cfg().holograms().enabled()
            || service.isBedrock(viewerId) || !show.matches(service.plugin(), player)) {
            despawnObjectLines(viewerId, null);
            return;
        }
        ResolvedPresentation presentation = selectPresentation(player);
        Location anchor = objectAnchor;
        if (anchor == null || presentation.lines() == EMPTY_LINES
            || player.getWorld() != anchor.getWorld()
            || service.plugin().runtime().governor().tier(player, VisibilityGovernor.Surface.HOLOGRAM,
                player.getLocation().distanceSquared(anchor)) == VisibilityGovernor.Tier.CULLED) {
            despawnObjectLines(viewerId, null);
            return;
        }
        String objectKey = presentation.lines().viewerObjects()
            ? presentation.key() + "@" + viewerId : presentation.key();
        List<HologramLineRenderer.ObjectLine> lines = objectsByPage.computeIfAbsent(objectKey,
            ignored -> buildObjectLines(presentation.lines(), anchor, presentation.style()));
        List<HologramLineRenderer.ObjectLine> visible = new ArrayList<>(lines.size());
        for (HologramLineRenderer.ObjectLine line : lines) {
            if (line.source().show().matches(service.plugin(), player)) {
                visible.add(line);
            }
        }
        int[] entityIds = new int[visible.size()];
        for (int index = 0; index < visible.size(); index++) {
            entityIds[index] = visible.get(index).display().id();
        }
        SpawnedObjects current = objectViewers.get(viewerId);
        if (current != null && current.player() == player && Arrays.equals(current.entityIds(), entityIds)) {
            current.group().refresh();
            refreshScaledText(viewerId, player, presentation.lines(), visible, true);
            if (presentation.lines().rawEntities()) {
                updateRawObjectPositions(player, anchor, presentation.style(), visible, current.group().visible());
            }
            return;
        }
        despawnObjectLines(viewerId, objectKey);
        if (visible.isEmpty()) {
            return;
        }
        if (presentation.lines().rawEntities()) {
            updateRawObjectPositions(player, anchor, presentation.style(), visible, false);
        }
        refreshScaledText(viewerId, player, presentation.lines(), visible, false);
        DisplayEntityGroup group = DisplayEntityManager.group(player, VisibilityGovernor.Surface.HOLOGRAM);
        objectViewers.put(viewerId, new SpawnedObjects(player, objectKey, entityIds, group));
        group.batch(() -> {
            for (HologramLineRenderer.ObjectLine line : visible) {
                UUID handle = DisplayEntityManager.add(group, line.display());
                DisplayEntityManager.spawn(handle, player);
            }
        });
    }

    private void updateRawObjectPositions(Player player, Location anchor, IconDisplayStyle style,
                                          List<HologramLineRenderer.ObjectLine> lines, boolean send) {
        ParticleFrame frame = particleFrame(player, anchor, style);
        Location eye = player.getEyeLocation();
        List<PacketWrapper<?>> updates = new ArrayList<>();
        for (HologramLineRenderer.ObjectLine line : lines) {
            if (line.source().kind() != HologramLine.Kind.ENTITY) {
                continue;
            }
            DisplayEntity display = line.display();
            Location position = HologramLineRenderer.rawPosition(line, frame, eye);
            if (display.location().subtract(PacketUtils.vector3d(position.toVector())).lengthSquared() > 1.0E-8D
                || Math.abs(display.yaw() - position.getYaw()) > 0.001F) {
                updates.add(display.goTo(position));
                updates.add(display.headLook());
            }
        }
        if (send && !updates.isEmpty()) {
            PacketUtils.send(player, updates);
        }
    }

    private void refreshScaledText(UUID viewerId, Player player, LineSet snapshot,
                                   List<HologramLineRenderer.ObjectLine> visible, boolean spawned) {
        if (!snapshot.scaledText()) {
            return;
        }
        Map<Integer, ScaledTextRender> rendered = scaledTexts.computeIfAbsent(viewerId,
            ignored -> new ConcurrentHashMap<>());
        TextPipeline pipeline = service.plugin().runtime().text();
        long nowMs = System.currentTimeMillis();
        long emojiGeneration = TextPipeline.emojiGeneration();
        long renderGeneration = pipeline.renderGeneration();
        long animationGeneration = service.animationGeneration();
        List<PacketWrapper<?>> updates = new ArrayList<>();
        for (HologramLineRenderer.ObjectLine line : visible) {
            if (!line.source().isScaledText()) {
                continue;
            }
            DisplayEntity display = line.display();
            ScaledTextRender cached = rendered.get(display.id());
            if (cached != null && cached.lineGeneration() == snapshot.generation()
                && cached.emojiGeneration() == emojiGeneration && cached.renderGeneration() == renderGeneration
                && cached.animationGeneration() == animationGeneration
                && (!cached.dynamic() || nowMs < cached.refreshAfterMs())) {
                continue;
            }
            String raw = line.source().text();
            boolean dynamic = TextPipeline.viewerSpecific(raw) || TextPipeline.containsExpression(raw)
                || HologramMath.containsRegisteredFunction(raw, pipeline::hasFunction);
            AnimationTemplate template = service.animator().compileTemplate(List.of(raw),
                value -> pipeline.renderParticleText(player, value).text());
            String sub = scaledTextSub(viewerId, display.id());
            String text;
            if (template != null) {
                text = template.compose(nowMs);
                service.animator().publish(scaledTextGroup(), sub,
                    new HologramAnimator.Target(display.id(), template, List.of(player)));
            } else {
                service.animator().remove(scaledTextGroup(), sub);
                text = pipeline.renderParticleText(player, raw).text();
            }
            rendered.put(display.id(), new ScaledTextRender(snapshot.generation(), emojiGeneration,
                renderGeneration, animationGeneration, nowMs + refresh.contentInterval(refreshTicks) * 50L,
                dynamic, text));
            if (cached != null && text.equals(cached.text())) {
                continue;
            }
            Component component = TextUtils.parse(text);
            display.text(component);
            if (spawned) {
                updates.add(DisplayEntity.textUpdate(display.id(), component));
            }
        }
        if (!updates.isEmpty()) {
            PacketUtils.send(player, updates);
        }
    }

    private String scaledTextGroup() {
        return animatorGroup + "#scaled";
    }

    private static String scaledTextSub(UUID viewerId, int entityId) {
        return viewerId + ":" + entityId;
    }

    private void forgetScaledText(UUID viewerId) {
        Map<Integer, ScaledTextRender> removed = scaledTexts.remove(viewerId);
        if (removed == null) {
            return;
        }
        for (Integer entityId : removed.keySet()) {
            service.animator().remove(scaledTextGroup(), scaledTextSub(viewerId, entityId));
        }
    }

    private void despawnObjectLines(UUID viewerId, String retainedKey) {
        forgetScaledText(viewerId);
        SpawnedObjects removed = objectViewers.remove(viewerId);
        if (removed != null && !removed.pageKey().equals(retainedKey) && removed.pageKey().endsWith("@" + viewerId)) {
            objectsByPage.remove(removed.pageKey());
        }
        if (removed == null) {
            return;
        }
        DisplayEntityManager.retire(service.plugin(), removed.group());
    }

    private void clearObjectLines() {
        for (UUID viewerId : List.copyOf(objectViewers.keySet())) {
            despawnObjectLines(viewerId, null);
        }
        objectsByPage.clear();
        scaledTexts.clear();
        service.animator().removeGroup(scaledTextGroup());
        objectAnchor = null;
        objectLinesGeneration = Long.MIN_VALUE;
    }

}
