package art.arcane.gloss.drop;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.hologram.RegionVisibility;
import art.arcane.gloss.hologram.ViewerDisplayBudget;
import art.arcane.gloss.service.VisibilityGovernor;
import art.arcane.gloss.GlossConfig;
import art.arcane.gloss.bedrock.BedrockPolicy;
import art.arcane.gloss.bedrock.BedrockSurface;
import art.arcane.gloss.api.ParticleLayer;
import art.arcane.gloss.api.HologramPresentation;
import art.arcane.gloss.api.TemporaryHologram;
import art.arcane.gloss.hologram.DisplayVisibility;
import art.arcane.gloss.hologram.HologramMath;
import art.arcane.gloss.particle.ParticleFrame;
import art.arcane.gloss.particle.ParticleRect;
import art.arcane.gloss.particle.ParticleText;
import art.arcane.gloss.particle.ParticleTextLayout;
import art.arcane.gloss.service.AdmissionBudget;
import art.arcane.gloss.hologram.TextDisplayStyle;
import art.arcane.gloss.text.TextPipeline;
import art.arcane.gloss.api.HologramBox;
import art.arcane.gloss.api.IconDisplayStyle;
import art.arcane.volmlib.projection.ProjectionViewAccess;
import art.arcane.volmlib.util.scheduling.FoliaScheduler;
import org.bukkit.Color;
import org.bukkit.Location;
import org.bukkit.Material;
import org.bukkit.NamespacedKey;
import org.bukkit.World;
import org.bukkit.block.Block;
import org.bukkit.block.data.BlockData;
import org.bukkit.block.data.Levelled;
import org.bukkit.entity.BlockDisplay;
import org.bukkit.entity.Display;
import org.bukkit.entity.Entity;
import org.bukkit.entity.Item;
import org.bukkit.entity.ItemDisplay;
import org.bukkit.entity.Player;
import org.bukkit.inventory.ItemStack;
import org.bukkit.persistence.PersistentDataType;
import org.bukkit.util.Transformation;
import org.bukkit.util.Vector;
import org.joml.Quaternionf;
import org.joml.Vector3f;

import java.util.HashSet;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicReference;
import java.util.function.Function;

final class RealDropService {
    private static final float DEG_TO_RAD = (float) (Math.PI / 180.0D);
    private static final int MAX_VISUALS = 5;
    private static final double VANILLA_ITEM_GRAVITY = 0.04D;
    private static final double WATER_BUOYANCY_STEP = 0.02D;
    private static final double BOUNCE_MIN_APPROACH = 0.08D;
    private static final double ACTIVE_CARRIER_POSITION_EPSILON = 1.0E-7D;
    private static final double SETTLED_CARRIER_POSITION_EPSILON = 1.0D / 512.0D;
    private static final int MAX_DYNAMIC_LIGHTS_PER_CHUNK = 8;
    static final int MISSING_VISUAL_TEARDOWN_TICKS = 2;
    private static final int DYNAMIC_LIGHT_UPDATE_TICKS = 4;
    static final int MAX_ACTIVE_PRESENTATIONS = 2048;

    private final Gloss plugin;
    private final NamespacedKey markerKey;
    private final NamespacedKey ownerKey;
    private final NamespacedKey restoreNameKey;
    private final NamespacedKey restoreVisibilityKey;
    private final Map<UUID, State> states;
    private final Map<ChunkKey, Integer> chunkUsage;
    private final Map<LightKey, UUID> lightOwners;
    private final Map<ChunkKey, Integer> lightChunkUsage;
    private final AdmissionBudget admissions;
    private final boolean detachedRegionizedDisplays;

    private volatile boolean running;
    private volatile long generation;
    private volatile ProjectionViewAccess projectionViews;

    RealDropService(Gloss plugin) {
        this.plugin = plugin;
        this.markerKey = new NamespacedKey(plugin, "real_drop");
        this.ownerKey = new NamespacedKey(plugin, "real_drop_owner");
        this.restoreNameKey = new NamespacedKey(plugin, "real_drop_name_visible");
        this.restoreVisibilityKey = new NamespacedKey(plugin, "real_drop_entity_visible");
        this.states = new ConcurrentHashMap<>();
        this.chunkUsage = new ConcurrentHashMap<>();
        this.lightOwners = new ConcurrentHashMap<>();
        this.lightChunkUsage = new ConcurrentHashMap<>();
        this.admissions = new AdmissionBudget(MAX_ACTIVE_PRESENTATIONS);
        this.detachedRegionizedDisplays = plugin.runtime().scheduler().isFoliaThreading();
    }

    void enable() {
        if (projectionViews == null) {
            projectionViews = new ProjectionViewAccess(plugin);
        }
        generation++;
        running = true;
    }

    void disable() {
        running = false;
        generation++;
        ProjectionViewAccess views = projectionViews;
        projectionViews = null;
        if (views != null) {
            views.close();
        }
        List<State> snapshot = new ArrayList<>(states.values());
        for (State state : snapshot) {
            state.closed = true;
            if (plugin.runtime().scheduler().isOwnedByCurrentRegion(state.item)) {
                teardownOwned(state);
            } else {
                scheduleTeardown(state);
            }
        }
    }

    void present(Item item, Label label, RealDropConditionPlan.Selection selection) {
        if (item == null) {
            return;
        }
        if (!plugin.runtime().scheduler().isOwnedByCurrentRegion(item)) {
            plugin.runtime().scheduler().runEntity(item, () -> presentOwned(item, label, selection));
            return;
        }
        presentOwned(item, label, selection);
    }

    void remove(Item item) {
        if (item == null) {
            return;
        }
        State state = states.get(item.getUniqueId());
        if (state == null) {
            if (plugin.runtime().scheduler().isOwnedByCurrentRegion(item)) {
                healOwned(item);
            } else {
                plugin.runtime().scheduler().runEntity(item, () -> healOwned(item));
            }
            return;
        }
        state.closed = true;
        if (plugin.runtime().scheduler().isOwnedByCurrentRegion(item)) {
            teardownOwned(state);
        } else {
            scheduleTeardown(state);
        }
    }

    int activeCount() {
        return states.size();
    }

    Label preservedLabel(Item item) {
        State state = states.get(item.getUniqueId());
        boolean visible = state != null && !state.closed
            ? state.restoreNameVisible : item.isCustomNameVisible();
        return visible ? Label.rendered(item.getCustomName()) : Label.none();
    }

    private void presentOwned(Item item, Label requestedLabel,
                              RealDropConditionPlan.Selection selection) {
        State existing = states.get(item.getUniqueId());
        if (existing == null) {
            healOwned(item);
        }
        Label label = effectiveLabel(item, requestedLabel);
        GlossConfig.RealDrops config = selection.style().config();
        if (!running || !config.enabled() || selection.emptyAudience() || !eligible(item, config)) {
            if (existing != null) {
                existing.closed = true;
                teardownOwned(existing);
            } else {
                healOwned(item);
            }
            return;
        }
        if (existing != null && existing.generation == generation && !existing.closed
            && existing.selection.style() == selection.style()) {
            existing.selection = selection;
            if (!presentationOwned(existing)) {
                moveCarrier(existing, config.limits().updateIntervalTicks());
                scheduleRetry(item, existing, requestedLabel);
                return;
            }
            refreshOwned(existing, label);
            return;
        }
        if (existing != null) {
            existing.closed = true;
            teardownOwned(existing);
        }
        createOwned(item, label, selection);
    }

    private void scheduleRetry(Item item, State state, Label requestedLabel) {
        state.pendingLabel = requestedLabel;
        if (state.retryPending) {
            return;
        }
        state.retryPending = true;
        plugin.runtime().scheduler().runEntity(item, () -> retryPresent(item, state), 1);
    }

    private void retryPresent(Item item, State state) {
        state.retryPending = false;
        if (state.closed || states.get(state.itemId) != state) {
            return;
        }
        presentOwned(item, state.pendingLabel, state.selection);
    }

    private void createOwned(Item item, Label label, RealDropConditionPlan.Selection selection) {
        if (!item.isValid() || item.isDead()) {
            return;
        }
        long createGeneration = generation;
        if (!running) {
            healOwned(item);
            return;
        }
        AdmissionBudget.Lease admission = admissions.tryAcquire();
        if (admission == null) {
            healOwned(item);
            return;
        }
        ChunkKey reservedChunk = null;
        int reserved = 0;
        boolean chunkReserved = false;
        State state = null;
        try {
            GlossConfig.RealDrops config = selection.style().config();
            ItemStack stack = item.getItemStack();
            int visualCount = desiredVisualCount(stack, config);
            boolean createLabel = config.labels().enabled() && !label.lines().isEmpty();
            reserved = visualCount + (createLabel ? labelVisualCount(config.labels().box()) : 0);
            reservedChunk = chunkKey(item.getLocation());
            if (!reserve(reservedChunk, reserved, config.limits().maxVisualsPerChunk())) {
                admission.close();
                healOwned(item);
                return;
            }
            chunkReserved = true;

            Boolean visibleByDefault = DisplayVisibility.isVisibleByDefault(item);
            boolean restoreVisibility = visibleByDefault == null || visibleByDefault;
            boolean restoreName = item.isCustomNameVisible();
            state = new State(
                item, createGeneration, reservedChunk, reserved, restoreVisibility, restoreName,
                item.hasGravity(), admission, selection);
            state.displayBudget = new ViewerDisplayBudget(plugin, () -> VisibilityGovernor.Surface.DROP);
            state.modelKind = RealDropModel.modelKind(stack.getType());
            state.lastPollDelayTicks = config.limits().updateIntervalTicks();
            Quaternionf initialRotation = RealDropModel.baseRotation(state.modelKind);
            if (item.isOnGround()) {
                initialRotation.set(landingRotation(state, config));
            }
            state.animation = new RealDropAnimationState(
                initialRotation, RealDropModel.spin(item.getUniqueId(), 0, config.motion()), item.isOnGround());
            state.velocity = item.getVelocity();
            state.lastVelocityY = state.velocity.getY();
            state.lastItemX = item.getLocation().getX();
            state.lastItemZ = item.getLocation().getZ();
            state.onGround = item.isOnGround();
            state.inWater = item.isInWater();
            state.inLava = inLava(item);
            refreshEnvironment(state, selection.style().script());
            state.authoredSample = authoredAnimationSample(state);
            applyAuthoredPhysics(state, state.authoredSample.physics());
            updateAuthoredLight(state, state.authoredSample.lightLevel());
            states.put(item.getUniqueId(), state);
            if (!presentationStillCurrent(running, generation, createGeneration, config.enabled())) {
                state.closed = true;
                teardownOwned(state);
                return;
            }

            for (int index = 0; index < visualCount; index++) {
                state.visuals.add(spawnVisual(state, stack, index, visualCount, config));
            }
            visualsChanged(state);
            if (createLabel) {
                state.label = spawnLabel(state, label, config);
                state.labelText = label.text();
                state.labelAuthoredText = label.authoredText();
                state.labelRenderer = label.renderer();
                state.labelPersonalized = label.personalized();
                state.labelReserved = labelVisualCount(config.labels().box());
            }
            item.getPersistentDataContainer().set(markerKey, PersistentDataType.BOOLEAN, true);
            item.getPersistentDataContainer().set(restoreNameKey, PersistentDataType.BOOLEAN, restoreName);
            item.getPersistentDataContainer().set(restoreVisibilityKey, PersistentDataType.BOOLEAN, restoreVisibility);
            DisplayVisibility.setVisibleByDefault(item,
                restoreVisibility);
            if (createLabel && restoreName) {
                item.setCustomNameVisible(false);
            }
            state.stackType = stack.getType();
            state.stackAmount = stack.getAmount();
            state.desiredVisuals = visualCount;
            applyPose(state, state.animation.rotation(), state.onGround
                ? config.landing().transitionTicks()
                : config.limits().updateIntervalTicks());
            if (!presentationStillCurrent(running, generation, createGeneration, config.enabled())) {
                state.closed = true;
                teardownOwned(state);
                return;
            }
            reconcileAudience(state);
            emitParticles(state, config);
            scheduleTick(state, config.limits().updateIntervalTicks());
        } catch (RuntimeException | Error failure) {
            try {
                if (state == null) {
                    if (chunkReserved) {
                        release(reservedChunk, reserved);
                    }
                    admission.close();
                    healOwned(item);
                } else {
                    state.closed = true;
                    teardownOwned(state);
                }
            } catch (RuntimeException | Error cleanupFailure) {
                failure.addSuppressed(cleanupFailure);
            }
            Gloss.logExceptionStackThrottled(false, "real-drop-create", failure,
                "Could not create a real-drop presentation for item %s.", item.getUniqueId());
            if (failure instanceof Error error) {
                throw error;
            }
        }
    }

    private Display spawnVisual(State state, ItemStack stack, int index, int count,
                                GlossConfig.RealDrops config) {
        if (index < MAX_VISUALS) {
            state.appliedGlow[index] = 0;
            state.appliedViewRange[index] = -1.0F;
        }
        PresentationSample sample = presentationSample(state, index, count);
        World world = state.item.getWorld();
        Display display;
        if (state.modelKind == RealDropModel.ModelKind.FLAT) {
            ItemDisplay itemDisplay = world.spawn(state.item.getLocation(), ItemDisplay.class,
                spawned -> DisplayVisibility.hideByDefault(spawned));
            itemDisplay.setItemDisplayTransform(ItemDisplay.ItemDisplayTransform.FIXED);
            setDisplayContent(itemDisplay, stack);
            display = itemDisplay;
        } else {
            BlockDisplay blockDisplay = world.spawn(state.item.getLocation(), BlockDisplay.class,
                spawned -> DisplayVisibility.hideByDefault(spawned));
            setDisplayContent(blockDisplay, stack);
            display = blockDisplay;
        }
        display.setPersistent(false);
        display.setViewRange(HologramMath.viewRangeMultiplier(config.limits().viewRange()));
        display.setInterpolationDelay(0);
        display.setInterpolationDuration(config.limits().updateIntervalTicks());
        display.getPersistentDataContainer().set(ownerKey, PersistentDataType.STRING,
            state.item.getUniqueId().toString());

        if (index > 0 && usesPassengerCarrier(detachedRegionizedDisplays)
            && !carrier(state).addPassenger(display)) {
            display.remove();
            throw new IllegalStateException("Display carrier refused an additional dropped-item model");
        }
        applyVisualTransformation(display, state, index, state.animation.rotation(), config, sample);
        applyPresentation(state, index, display, sample, config);
        return display;
    }

    private TemporaryHologram spawnLabel(State state, Label label, GlossConfig.RealDrops config) {
        TemporaryHologram hologram = plugin.runtime().holograms().createTemporary(
            "real-drop-label-" + state.itemId,
            state.item.getLocation().add(0, config.labels().yOffset(), 0), Long.MAX_VALUE);
        plugin.runtime().holograms().setVisibilitySurface(hologram, VisibilityGovernor.Surface.DROP);
        plugin.runtime().holograms().setRefresh(hologram, config.labels().refresh());
        try {
            hologram.setStyle(config.labels().style());
            hologram.setBox(config.labels().box());
            DropNameService.applyLabelText(hologram, label);
            if (!state.selection.universalAudience()) {
                plugin.runtime().holograms().setViewerCondition(hologram,
                    viewer -> !state.closed && audienceVisible(state, viewer));
            }
            return hologram;
        } catch (RuntimeException | Error failure) {
            try {
                hologram.destroy();
            } catch (RuntimeException | Error cleanupFailure) {
                failure.addSuppressed(cleanupFailure);
            }
            throw failure;
        }
    }

    private void refreshOwned(State state, Label label) {
        if (!state.item.isValid() || state.item.isDead()) {
            retire(state);
            return;
        }
        try {
            GlossConfig.RealDrops config = state.selection.style().config();
            refreshVisuals(state, config);
            refreshLabel(state, label, config);
            reconcileAudience(state);
        } catch (RuntimeException failure) {
            failState(state, failure);
        }
    }

    private void refreshVisuals(State state, GlossConfig.RealDrops config) {
        boolean poseRefreshRequired = false;
        for (int index = state.visuals.size() - 1; index >= 0; index--) {
            Display display = state.visuals.get(index);
            if (!display.isValid()) {
                state.visuals.remove(index);
                release(state.chunkKey, 1);
                state.reserved--;
                poseRefreshRequired = true;
            }
        }
        ItemStack stack = state.item.getItemStack();
        Material stackType = stack.getType();
        int stackAmount = stack.getAmount();
        if (stackChanged(state.stackType, state.stackAmount, stackType, stackAmount)) {
            RealDropModel.ModelKind nextKind = RealDropModel.modelKind(stackType);
            if (usesBlockDisplay(state.modelKind) != usesBlockDisplay(nextKind)) {
                replaceVisuals(state, stack, nextKind, config);
            } else {
                state.modelKind = nextKind;
                for (Display display : state.visuals) {
                    setDisplayContent(display, stack);
                }
            }
            state.stackType = stackType;
            state.stackAmount = stackAmount;
            state.desiredVisuals = desiredVisualCount(stack, config);
            poseRefreshRequired = true;
        }
        int desired = state.desiredVisuals;
        int delta = desired - state.visuals.size();
        if (delta > 0 && reserve(state.chunkKey, delta, config.limits().maxVisualsPerChunk())) {
            state.reserved += delta;
            for (int index = state.visuals.size(); index < desired; index++) {
                state.visuals.add(spawnVisual(state, stack, index, desired, config));
            }
            poseRefreshRequired = true;
        } else if (delta < 0) {
            for (int index = state.visuals.size() - 1; index >= desired; index--) {
                removeEntity(state.visuals.remove(index));
                release(state.chunkKey, 1);
                state.reserved--;
            }
            poseRefreshRequired = true;
        }
        if (poseRefreshRequired) {
            visualsChanged(state);
            applyPose(state, state.animation.rotation(), config.limits().updateIntervalTicks());
        }
    }

    /**
     * The tick path never deep-copies item meta to notice a swap: type plus amount decides the model
     * kind and the visual count, and a plugin that rewrites a dropped stack in place refreshes it
     * through the drop API.
     */
    static boolean stackChanged(Material appliedType, int appliedAmount, Material type, int amount) {
        return appliedType != type || appliedAmount != amount;
    }

    private static void visualsChanged(State state) {
        state.visualsRevision++;
        state.visualsView = null;
    }

    private void replaceVisuals(State state, ItemStack stack, RealDropModel.ModelKind nextKind,
                                GlossConfig.RealDrops config) {
        int count = state.visuals.size();
        for (Display display : state.visuals) {
            removeEntity(display);
        }
        state.visuals.clear();
        state.modelKind = nextKind;
        for (int index = 0; index < count; index++) {
            state.visuals.add(spawnVisual(state, stack, index, count, config));
        }
        visualsChanged(state);
    }

    private static int labelVisualCount(HologramBox box) {
        if (!box.enabled()) {
            return 1;
        }
        return 1 + ((box.backgroundArgb().argb() >>> 24) == 0 ? 0 : 1)
            + (box.borderWidth() == 0 || (box.borderArgb().argb() >>> 24) == 0 ? 0 : 4);
    }

    private void refreshLabel(State state, Label label, GlossConfig.RealDrops config) {
        boolean wanted = config.labels().enabled() && !label.lines().isEmpty();
        if (!wanted) {
            if (state.label != null) {
                state.label.destroy();
                state.label = null;
                state.labelText = "";
                state.labelAuthoredText = "";
                state.labelRenderer = null;
                state.labelPersonalized = false;
                release(state.chunkKey, state.labelReserved);
                state.reserved -= state.labelReserved;
                state.labelReserved = 0;
            }
            state.item.setCustomNameVisible(state.restoreNameVisible && state.item.getCustomName() != null);
            return;
        }
        state.item.setCustomNameVisible(false);
        if (state.label == null) {
            if (!reserve(state.chunkKey, labelVisualCount(config.labels().box()), config.limits().maxVisualsPerChunk())) {
                state.label = null;
                return;
            }
            state.labelReserved = labelVisualCount(config.labels().box());
            state.reserved += state.labelReserved;
            state.label = spawnLabel(state, label, config);
            state.labelText = label.text();
            state.labelAuthoredText = label.authoredText();
            state.labelRenderer = label.renderer();
            state.labelPersonalized = label.personalized();
            return;
        }
        String text = label.text();
        if (!text.equals(state.labelText) || !label.authoredText().equals(state.labelAuthoredText)
            || label.renderer() != state.labelRenderer) {
            DropNameService.applyLabelText(state.label, label);
            state.labelText = text;
        }
        state.labelAuthoredText = label.authoredText();
        state.labelRenderer = label.renderer();
        state.labelPersonalized = label.personalized();
    }

    private void tick(State state) {
        try {
            tickOwned(state);
        } catch (RuntimeException failure) {
            failState(state, failure);
        }
    }

    private void tickOwned(State state) {
        if (state.closed || state.generation != generation || states.get(state.item.getUniqueId()) != state) {
            return;
        }
        GlossConfig.RealDrops config = state.selection.style().config();
        if (!running || !config.enabled() || !state.item.isValid() || state.item.isDead()) {
            state.closed = true;
            teardownOwned(state);
            return;
        }
        if (!eligible(state.item, config)) {
            state.closed = true;
            teardownOwned(state);
            return;
        }

        int elapsed = Math.max(1, state.lastPollDelayTicks);
        if (particleOnlyPoll(state.fullPollRemainingTicks, elapsed)) {
            state.fullPollRemainingTicks -= elapsed;
            state.pendingElapsedTicks += elapsed;
            emitParticles(state, config);
            schedulePoll(state, config, state.fullPollRemainingTicks);
            return;
        }

        if (!state.selection.universalAudience()) {
            state.selection = state.selection.refreshSnapshot(state.item);
        }

        RealDropScriptPlan scriptPlan = state.selection.style().script();
        int elapsedTicks = state.pendingElapsedTicks + elapsed;
        state.pendingElapsedTicks = 0;
        state.animationAgeTicks += elapsedTicks;
        applyAuthoredPhysics(state, state.authoredSample.physics());
        boolean onGround = state.item.isOnGround();
        Location itemLocation = state.item.getLocation();
        double deltaX = itemLocation.getX() - state.lastItemX;
        double deltaZ = itemLocation.getZ() - state.lastItemZ;
        boolean previousInWater = state.inWater;
        boolean inWater = state.item.isInWater();
        state.inWater = inWater;
        state.inLava = inLava(state.item);
        PhysicsResult physics = state.authoredSample.physics()
            ? applyPhysics(state, config, onGround, inWater, elapsedTicks)
            : new PhysicsResult(state.item.getVelocity(), false);
        Vector velocity = physics.velocity();
        state.velocity = velocity;
        refreshEnvironment(state, scriptPlan);
        double velocityY = velocity.getY();
        boolean bounced = physics.bounced() || (!onGround && state.lastVelocityY < -0.02D && velocityY > 0.02D);
        if (bounced) {
            state.bounceRevision++;
            if (config.motion().changeOnBounce()) {
                state.animation.angularVelocity(
                    RealDropModel.spin(state.item.getUniqueId(), state.bounceRevision, config.motion()));
            }
        }
        boolean supported = onGround && !bounced;
        double impactSpeed = onGround && !state.onGround ? Math.max(0.0D, -state.lastVelocityY) : 0.0D;
        RealDropAnimationState.Phase previousPhase = state.animation.phase();
        RealDropAnimationFrame frame = RealDropAnimationEngine.advance(
            state.item.getUniqueId(), state.modelKind, state.animation,
            new RealDropAnimationInput(
                elapsedTicks, supported, inWater, state.inLava, bounced,
                state.onGround ? deltaX : 0.0D, state.onGround ? deltaZ : 0.0D,
                velocity.getX(), velocityY, velocity.getZ(), impactSpeed),
            config);
        recordAnimationEvents(state, previousPhase, frame.phase(), previousInWater, inWater,
            onGround && !state.onGround, bounced);
        RealDropAnimationPlan plan = state.selection.style().animation();
        List<RealDropAnimationPlan.ActiveClip> clips = authoredAnimationClips(state, plan);
        RealDropAnimationPlan.AnimationSample sampledAnimation = authoredAnimationSample(state, plan, clips);
        boolean authoredChanged = !sampledAnimation.equals(state.authoredSample);
        state.authoredSample = sampledAnimation;
        updateAuthoredLight(state, state.authoredSample.lightLevel());
        state.settled = frame.settled();
        boolean authoredContinuous = authoredAnimationRequiresContinuousUpdates(state, plan, clips);
        int pollDelayTicks = frame.settled()
            && ((scriptPlan != null && scriptPlan.continuousUpdatesRequired()) || authoredContinuous)
            ? config.limits().updateIntervalTicks()
            : frame.pollDelayTicks();
        if (!presentationOwned(state)) {
            if (visualsVanished(state)) {
                state.closed = true;
                teardownOwned(state);
                return;
            }
            moveCarrier(state, frame.interpolationTicks());
            state.animation.markPoseDirty();
            state.onGround = supported;
            state.lastVelocityY = velocityY;
            state.lastItemX = itemLocation.getX();
            state.lastItemZ = itemLocation.getZ();
            reconcileAudience(state);
            emitParticles(state, config);
            schedulePoll(state, config, pollDelayTicks);
            return;
        }
        if (!moveReservation(state, chunkKey(state.item.getLocation()), config.limits().maxVisualsPerChunk())) {
            state.closed = true;
            teardownOwned(state);
            return;
        }
        refreshVisuals(state, config);
        state.missingVisualTicks = 0;
        moveCarrier(state, frame.interpolationTicks());

        state.onGround = supported;
        if (frame.poseChanged() || authoredChanged
            || (scriptPlan != null && scriptPlan.continuousUpdatesRequired())) {
            applyPose(state, frame.rotation(), frame.interpolationTicks());
        }
        state.lastVelocityY = velocityY;
        state.lastItemX = itemLocation.getX();
        state.lastItemZ = itemLocation.getZ();
        reconcileAudience(state);
        emitParticles(state, config);
        schedulePoll(state, config, pollDelayTicks);
    }

    /**
     * Particle layers keep their configured emission rate on a settled drop by polling at the layer
     * rate; the polls in between the settled cadence only emit, so the stack, carrier and surface
     * checks stay on {@code settledPollIntervalTicks}.
     */
    static boolean particleOnlyPoll(int fullPollRemainingTicks, int elapsedTicks) {
        return fullPollRemainingTicks > elapsedTicks;
    }

    private void schedulePoll(State state, GlossConfig.RealDrops config, int fullPollTicks) {
        state.fullPollRemainingTicks = fullPollTicks;
        int delay = Math.max(1, particlePollDelay(config.particleLayers(), fullPollTicks,
            plugin.runtime().cfg().particles().enabled()));
        state.lastPollDelayTicks = delay;
        scheduleTick(state, delay);
    }

    private void failState(State state, RuntimeException failure) {
        state.closed = true;
        teardownOwned(state);
        Gloss.logExceptionStackThrottled(false, "real-drop-update", failure,
            "Could not update a real-drop presentation for item %s.", state.item.getUniqueId());
    }

    private void applyPose(State state, Quaternionf rotation, int interpolationTicks) {
        GlossConfig.RealDrops config = state.selection.style().config();
        RealDropScriptPlan plan = state.selection.style().script();
        int count = state.visuals.size();
        RealDropScriptPlan.RealDropScriptSample sharedSample = plan != null && !plan.perModelRequired()
            ? sample(state, plan, 0, count)
            : null;
        for (int index = 0; index < count; index++) {
            Display display = state.visuals.get(index);
            if (!display.isValid()) {
                continue;
            }
            RealDropScriptPlan.RealDropScriptSample scriptSample = sharedSample != null
                ? sharedSample
                : sample(state, plan, index, count);
            PresentationSample presentation = composePresentation(state.authoredSample, scriptSample);
            Transformation transformation = visualTransformation(state, index, rotation, config, presentation);
            applyInterpolatedTransformation(display, transformation, interpolationTicks);
            applyPresentation(state, index, display, presentation, config);
        }
    }

    private void applyVisualTransformation(Display display, State state, int index,
                                           Quaternionf rotation, GlossConfig.RealDrops config,
                                           PresentationSample sample) {
        display.setTransformation(visualTransformation(state, index, rotation, config, sample));
    }

    private Transformation visualTransformation(State state, int index, Quaternionf rotation,
                                                GlossConfig.RealDrops config,
                                                PresentationSample sample) {
        RealDropModel.Offset offset = RealDropModel.offset(index, config.limits().spread());
        float scale = RealDropModel.scale(state.modelKind, config.scale());
        Quaternionf indexedRotation = RealDropModel.indexedRotation(rotation, index);
        Material material = state.item.getItemStack().getType();
        boolean grounded = state.item.isOnGround();
        if (sample.neutralTransform()) {
            if (state.modelKind != RealDropModel.ModelKind.FLAT) {
                return blockTransformation(material, indexedRotation, scale, scale, scale,
                    offset.x(), offset.y(), offset.z(), grounded);
            }
            return new Transformation(
                new Vector3f(offset.x(), offset.y() + RealDropModel.yOffset(
                    material, state.modelKind, scale, indexedRotation, grounded), offset.z()),
                indexedRotation,
                new Vector3f(scale, scale, scale),
                new Quaternionf());
        }
        Quaternionf posed = indexedRotation.rotateXYZ(
            (float) sample.rotationX() * DEG_TO_RAD,
            (float) sample.rotationY() * DEG_TO_RAD,
            (float) sample.rotationZ() * DEG_TO_RAD);
        float scaleX = scale * (float) sample.scaleX();
        float scaleY = scale * (float) sample.scaleY();
        float scaleZ = scale * (float) sample.scaleZ();
        if (state.modelKind != RealDropModel.ModelKind.FLAT) {
            return blockTransformation(material, posed, scaleX, scaleY, scaleZ,
                offset.x() + (float) sample.offsetX(),
                offset.y() + (float) sample.offsetY(),
                offset.z() + (float) sample.offsetZ(), grounded);
        }
        float baseY = RealDropModel.yOffset(material, state.modelKind, scale, posed, grounded);
        return new Transformation(
            new Vector3f(
                offset.x() + (float) sample.offsetX(),
                offset.y() + baseY + (float) sample.offsetY(),
                offset.z() + (float) sample.offsetZ()),
            posed,
            new Vector3f(
                scaleX,
                scaleY,
                scaleZ),
            new Quaternionf());
    }

    private static Transformation blockTransformation(Material material, Quaternionf rotation,
                                                      float scaleX, float scaleY, float scaleZ,
                                                      float offsetX, float offsetY, float offsetZ,
                                                      boolean grounded) {
        RealDropModel.BlockGeometry geometry = RealDropModel.blockGeometry(material);
        Vector3f transformedCenter = new Vector3f(
            geometry.centerX() * scaleX,
            geometry.centerY() * scaleY,
            geometry.centerZ() * scaleZ);
        rotation.transform(transformedCenter);
        float support = grounded
            ? RealDropModel.verticalHalfExtent(geometry, scaleX, scaleY, scaleZ, rotation)
            : 0.0F;
        return new Transformation(
            new Vector3f(
                offsetX - transformedCenter.x(),
                offsetY + support - transformedCenter.y(),
                offsetZ - transformedCenter.z()),
            rotation,
            new Vector3f(scaleX, scaleY, scaleZ),
            new Quaternionf());
    }

    private RealDropAnimationPlan.AnimationSample authoredAnimationSample(State state) {
        RealDropAnimationPlan plan = state.selection.style().animation();
        return authoredAnimationSample(state, plan, authoredAnimationClips(state, plan));
    }

    private RealDropAnimationPlan.AnimationSample authoredAnimationSample(
        State state,
        RealDropAnimationPlan plan,
        List<RealDropAnimationPlan.ActiveClip> clips
    ) {
        if (clips.isEmpty()) {
            return RealDropAnimationPlan.AnimationSample.neutral("");
        }
        return plan.sample(state.item.getItemStack().getType().name(), clips);
    }

    private boolean authoredAnimationRequiresContinuousUpdates(
        State state,
        RealDropAnimationPlan plan,
        List<RealDropAnimationPlan.ActiveClip> clips
    ) {
        if (clips.isEmpty()) {
            return false;
        }
        String material = state.item.getItemStack().getType().name();
        for (RealDropAnimationPlan.ActiveClip clip : clips) {
            if (plan.requiresContinuousUpdates(material, clip.trigger(), clip.elapsedTicks())) {
                return true;
            }
        }
        return false;
    }

    private static List<RealDropAnimationPlan.ActiveClip> authoredAnimationClips(
        State state,
        RealDropAnimationPlan plan
    ) {
        if (plan == null || !plan.enabled()) {
            return List.of();
        }
        return activeAnimationClips(state, plan, state.item.getItemStack().getType().name());
    }

    private static List<RealDropAnimationPlan.ActiveClip> activeAnimationClips(
        State state,
        RealDropAnimationPlan plan,
        String material
    ) {
        List<RealDropAnimationPlan.ActiveClip> active = new ArrayList<>(2 + state.eventTicks.size());
        active.add(new RealDropAnimationPlan.ActiveClip(
            GlossConfig.RealDrops.AnimationTrigger.SPAWN, state.animationAgeTicks));
        GlossConfig.RealDrops.AnimationTrigger phase = GlossConfig.RealDrops.AnimationTrigger.valueOf(
            state.animation.phase().name());
        active.add(new RealDropAnimationPlan.ActiveClip(phase, state.animation.phaseTicks()));
        for (Map.Entry<GlossConfig.RealDrops.AnimationTrigger, Long> entry : state.eventTicks.entrySet()) {
            double elapsed = state.animationAgeTicks - entry.getValue();
            double duration = plan.clipDurationTicks(material, entry.getKey());
            if (duration >= 0.0D && elapsed <= duration) {
                active.add(new RealDropAnimationPlan.ActiveClip(entry.getKey(), elapsed));
            }
        }
        return active;
    }

    /**
     * A presentation whose displays were removed under it (an admin kill, another plugin) keeps its
     * admission lease and chunk reservation while ticking with nothing to show. Two consecutive
     * empty polls tear it down so the next drop event can rebuild it.
     */
    private static boolean visualsVanished(State state) {
        state.missingVisualTicks = missingVisualStrikes(state.visuals, state.missingVisualTicks);
        return state.missingVisualTicks >= MISSING_VISUAL_TEARDOWN_TICKS;
    }

    static int missingVisualStrikes(List<Display> visuals, int strikes) {
        for (Display display : visuals) {
            if (display.isValid()) {
                return 0;
            }
        }
        return strikes + 1;
    }

    private static void recordAnimationEvents(
        State state,
        RealDropAnimationState.Phase previousPhase,
        RealDropAnimationState.Phase phase,
        boolean previousInWater,
        boolean inWater,
        boolean impact,
        boolean bounced
    ) {
        if (impact) {
            state.eventTicks.put(GlossConfig.RealDrops.AnimationTrigger.IMPACT, state.animationAgeTicks);
        }
        if (bounced) {
            state.eventTicks.put(GlossConfig.RealDrops.AnimationTrigger.BOUNCE, state.animationAgeTicks);
        }
        if (!previousInWater && inWater) {
            state.eventTicks.put(GlossConfig.RealDrops.AnimationTrigger.ENTER_FLUID, state.animationAgeTicks);
        } else if (previousInWater && !inWater) {
            state.eventTicks.put(GlossConfig.RealDrops.AnimationTrigger.EXIT_FLUID, state.animationAgeTicks);
        }
        if (phase == RealDropAnimationState.Phase.ROLLING && previousPhase != phase) {
            state.eventTicks.put(GlossConfig.RealDrops.AnimationTrigger.START_ROLL, state.animationAgeTicks);
        }
        if (phase == RealDropAnimationState.Phase.SETTLED && previousPhase != phase) {
            state.eventTicks.put(GlossConfig.RealDrops.AnimationTrigger.SETTLE, state.animationAgeTicks);
        }
        if (previousPhase == RealDropAnimationState.Phase.SETTLED && phase != previousPhase) {
            state.eventTicks.put(GlossConfig.RealDrops.AnimationTrigger.WAKE, state.animationAgeTicks);
        }
    }

    private static void applyAuthoredPhysics(State state, boolean physics) {
        if (!physics) {
            if (!state.animationPhysicsHeld) {
                state.animationPhysicsHeld = true;
                state.heldVelocity = state.item.getVelocity();
            }
            if (state.item.hasGravity()) {
                state.item.setGravity(false);
            }
            if (!state.item.getVelocity().isZero()) {
                state.item.setVelocity(new Vector());
            }
            return;
        }
        releaseAuthoredPhysics(state, true);
    }

    private static void releaseAuthoredPhysics(State state, boolean restoreVelocity) {
        if (!state.animationPhysicsHeld) {
            return;
        }
        state.animationPhysicsHeld = false;
        if (!state.item.isValid()) {
            return;
        }
        state.item.setGravity(state.restoreGravity);
        if (restoreVelocity && state.heldVelocity != null) {
            state.item.setVelocity(state.heldVelocity);
        }
        state.heldVelocity = null;
    }

    private void updateAuthoredLight(State state, int requestedLevel) {
        int lightLevel = Math.max(0, Math.min(15, requestedLevel));
        if (lightLevel <= 0) {
            removeAuthoredLight(state);
            return;
        }
        Location location = state.item.getLocation();
        LightKey next = new LightKey(
            location.getWorld().getUID(), location.getBlockX(), location.getBlockY(), location.getBlockZ());
        if (next.equals(state.lightBlock)) {
            if (state.lightLevel != lightLevel) {
                Block block = location.getBlock();
                if (block.getType() != Material.LIGHT) {
                    lightOwners.remove(next, state.item.getUniqueId());
                    releaseLight(state.lightChunk);
                    state.lightBlock = null;
                    state.lightChunk = null;
                    state.lightLevel = 0;
                    return;
                }
                placeOwnedLight(state, block, lightLevel);
            }
            return;
        }
        if (state.animationAgeTicks - state.lastLightUpdateTick < DYNAMIC_LIGHT_UPDATE_TICKS) {
            return;
        }
        state.lastLightUpdateTick = state.animationAgeTicks;
        removeAuthoredLight(state);
        ChunkKey chunk = new ChunkKey(next.worldId(), next.x() >> 4, next.z() >> 4);
        if (!reserveLight(chunk)) {
            return;
        }
        UUID previous = lightOwners.putIfAbsent(next, state.item.getUniqueId());
        if (previous != null) {
            releaseLight(chunk);
            return;
        }
        Block block = location.getWorld().getBlockAt(next.x(), next.y(), next.z());
        if (!block.getType().isAir()) {
            lightOwners.remove(next, state.item.getUniqueId());
            releaseLight(chunk);
            return;
        }
        state.lightBlock = next;
        state.lightChunk = chunk;
        placeOwnedLight(state, block, lightLevel);
    }

    private static void placeOwnedLight(State state, Block block, int lightLevel) {
        BlockData data = Material.LIGHT.createBlockData();
        if (!(data instanceof Levelled levelled)) {
            throw new IllegalStateException("LIGHT block data does not expose a level");
        }
        levelled.setLevel(lightLevel);
        block.setBlockData(levelled, false);
        state.lightLevel = lightLevel;
    }

    private void removeAuthoredLight(State state) {
        LightKey key = state.lightBlock;
        ChunkKey chunk = state.lightChunk;
        if (key == null || !lightOwners.remove(key, state.itemId)) {
            state.lightBlock = null;
            state.lightChunk = null;
            state.lightLevel = 0;
            return;
        }
        state.lightBlock = null;
        state.lightChunk = null;
        state.lightLevel = 0;
        releaseLight(chunk);
        World world = plugin.getServer().getWorld(key.worldId());
        if (world == null) {
            return;
        }
        Location location = new Location(world, key.x(), key.y(), key.z());
        Runnable removal = () -> {
            Block block = world.getBlockAt(key.x(), key.y(), key.z());
            if (!lightOwners.containsKey(key) && block.getType() == Material.LIGHT) {
                block.setType(Material.AIR, false);
            }
        };
        if (FoliaScheduler.isOwnedByCurrentRegion(location)) {
            removal.run();
        } else {
            FoliaScheduler.runRegion(plugin, location, removal);
        }
    }

    private boolean reserveLight(ChunkKey chunk) {
        AtomicBoolean accepted = new AtomicBoolean();
        lightChunkUsage.compute(chunk, (ignored, used) -> {
            int current = used == null ? 0 : used;
            if (current >= MAX_DYNAMIC_LIGHTS_PER_CHUNK) {
                return used;
            }
            accepted.set(true);
            return current + 1;
        });
        return accepted.get();
    }

    private void releaseLight(ChunkKey chunk) {
        if (chunk == null) {
            return;
        }
        lightChunkUsage.computeIfPresent(chunk, (ignored, used) -> used <= 1 ? null : used - 1);
    }

    private RealDropScriptPlan.RealDropScriptSample sample(State state, RealDropScriptPlan plan,
                                                           int index, int count) {
        if (plan == null) {
            return null;
        }
        ItemStack stack = state.item.getItemStack();
        return plan.sample(new RealDropScriptPlan.RealDropScriptContext(
            (System.nanoTime() - state.spawnNanos) / 1.0E9D,
            state.item.getTicksLived(),
            index,
            Math.max(1, count),
            stack.getAmount(),
            state.onGround,
            state.settled,
            state.animation.phase().name(),
            state.animation.phaseTicks() / 20.0D,
            state.animation.impactSpeed(),
            state.inWater,
            state.inLava,
            state.bounceRevision,
            state.velocity.getX(),
            state.velocity.getY(),
            state.velocity.getZ(),
            state.height,
            state.blockLight,
            state.skyLight,
            state.random,
            stack.getType().name(),
            state.modelKind));
    }

    private PresentationSample presentationSample(State state, int index, int count) {
        return composePresentation(state.authoredSample,
            sample(state, state.selection.style().script(), index, count));
    }

    private static PresentationSample composePresentation(
        RealDropAnimationPlan.AnimationSample authored,
        RealDropScriptPlan.RealDropScriptSample script
    ) {
        RealDropAnimationPlan.AnimationSample timeline = authored == null
            ? RealDropAnimationPlan.AnimationSample.neutral("")
            : authored;
        if (script == null) {
            return new PresentationSample(
                timeline.offsetX(), timeline.offsetY(), timeline.offsetZ(),
                timeline.rotationX(), timeline.rotationY(), timeline.rotationZ(),
                timeline.scaleX(), timeline.scaleY(), timeline.scaleZ(),
                (int) timeline.glowArgb(), timeline.visible());
        }
        return new PresentationSample(
            timeline.offsetX() + script.offsetX(),
            timeline.offsetY() + script.offsetY(),
            timeline.offsetZ() + script.offsetZ(),
            timeline.rotationX() + script.rotationX(),
            timeline.rotationY() + script.rotationY(),
            timeline.rotationZ() + script.rotationZ(),
            timeline.scaleX() * script.scaleX(),
            timeline.scaleY() * script.scaleY(),
            timeline.scaleZ() * script.scaleZ(),
            script.glowArgb() == 0 ? (int) timeline.glowArgb() : script.glowArgb(),
            timeline.visible() && script.visible());
    }

    private void applyPresentation(State state, int index, Display display,
                                   PresentationSample sample,
                                   GlossConfig.RealDrops config) {
        if (index >= MAX_VISUALS) {
            return;
        }
        int glow = sample.glowArgb();
        if (state.appliedGlow[index] != glow) {
            state.appliedGlow[index] = glow;
            if (glow == 0) {
                display.setGlowing(false);
                display.setGlowColorOverride(null);
            } else {
                display.setGlowColorOverride(Color.fromRGB((glow >> 16) & 0xFF, (glow >> 8) & 0xFF, glow & 0xFF));
                display.setGlowing(true);
            }
        }
        float viewRange = sample.visible()
            ? HologramMath.viewRangeMultiplier(config.limits().viewRange())
            : 0.0F;
        if (state.appliedViewRange[index] != viewRange) {
            state.appliedViewRange[index] = viewRange;
            display.setViewRange(viewRange);
        }
        int lightLevel = state.authoredSample == null ? 0 : state.authoredSample.lightLevel();
        if (state.appliedLightLevel[index] != lightLevel) {
            state.appliedLightLevel[index] = lightLevel;
            display.setBrightness(lightLevel <= 0 ? null : new Display.Brightness(lightLevel, lightLevel));
        }
    }

    private PhysicsResult applyPhysics(State state, GlossConfig.RealDrops config, boolean onGround,
                                       boolean inWater, int elapsedTicks) {
        GlossConfig.RealDrops.Physics physics = config.physics();
        Vector velocity = state.item.getVelocity();
        if (!physics.enabled()) {
            restoreGravity(state);
            return new PhysicsResult(velocity, false);
        }

        boolean floating = physics.gravityMultiplier() <= 0.0F;
        boolean desiredGravity = !floating;
        if (state.item.hasGravity() != desiredGravity) {
            state.item.setGravity(desiredGravity);
            state.gravityOverridden = true;
        }

        int intervalTicks = Math.max(1, elapsedTicks);
        double x = velocity.getX();
        double y = velocity.getY();
        double z = velocity.getZ();
        boolean changed = false;
        boolean bounced = false;

        if (floating && y != 0.0D) {
            y = 0.0D;
            changed = true;
        }
        if (!floating && physics.gravityMultiplier() != 1.0F && !onGround) {
            y -= VANILLA_ITEM_GRAVITY * (physics.gravityMultiplier() - 1.0F) * intervalTicks;
            changed = true;
        }
        if (inWater && physics.waterBuoyancy() > 0.0F) {
            y += WATER_BUOYANCY_STEP * physics.waterBuoyancy() * intervalTicks;
            changed = true;
        }
        if (inWater && physics.waterDrag() > 0.0F) {
            double retained = Math.pow(1.0D - physics.waterDrag(), intervalTicks);
            x *= retained;
            y *= retained;
            z *= retained;
            changed = true;
        }
        if (physics.bounce() > 0.0F && onGround && !state.onGround
            && state.lastVelocityY < -BOUNCE_MIN_APPROACH) {
            y = -state.lastVelocityY * physics.bounce();
            bounced = true;
            changed = true;
        }
        if (!changed) {
            return new PhysicsResult(velocity, false);
        }
        Vector applied = new Vector(x, y, z);
        state.item.setVelocity(applied);
        return new PhysicsResult(applied, bounced);
    }

    private void restoreGravity(State state) {
        if (!state.gravityOverridden) {
            return;
        }
        state.gravityOverridden = false;
        if (state.item.isValid()) {
            state.item.setGravity(state.restoreGravity);
        }
    }

    private static void refreshEnvironment(State state, RealDropScriptPlan plan) {
        if (plan == null || !plan.environmentRequired()) {
            return;
        }
        Location location = state.item.getLocation();
        int blockX = location.getBlockX();
        int blockY = location.getBlockY();
        int blockZ = location.getBlockZ();
        if (blockX != state.environmentBlockX || blockY != state.environmentBlockY
            || blockZ != state.environmentBlockZ) {
            state.environmentBlockX = blockX;
            state.environmentBlockY = blockY;
            state.environmentBlockZ = blockZ;
            state.blockLight = location.getBlock().getLightFromBlocks();
            state.skyLight = location.getBlock().getLightFromSky();
            state.surfaceY = RealDropSurfaceSampler.surfaceY(location);
        }
        state.height = Math.max(0.0D, location.getY() - state.surfaceY);
    }

    private static boolean inLava(Item item) {
        return item.getLocation().getBlock().getType() == Material.LAVA;
    }

    private Quaternionf landingRotation(State state, GlossConfig.RealDrops config) {
        return RealDropModel.landingRotation(state.item.getUniqueId(), state.modelKind, config.landing());
    }

    static void applyInterpolatedTransformation(Display display, Transformation transformation,
                                                int interpolationTicks) {
        int duration = Math.max(0, interpolationTicks);
        display.setInterpolationDuration(duration);
        if (duration > 0) {
            display.setInterpolationDelay(-1);
        }
        display.setTransformation(transformation);
    }

    private void scheduleTick(State state, int delayTicks) {
        if (state.closed || !running) {
            return;
        }
        boolean accepted = FoliaScheduler.runEntity(plugin, state.item,
            () -> tick(state), Math.max(1, delayTicks), () -> retire(state));
        if (!accepted) {
            retire(state);
        }
    }

    /** The poll rate a drop needs to keep every configured layer emitting at its own interval. */
    static int particlePollDelay(List<ParticleLayer> layers, int pollDelayTicks, boolean particlesEnabled) {
        if (!particlesEnabled || layers.isEmpty()) {
            return pollDelayTicks;
        }
        int delay = pollDelayTicks;
        for (ParticleLayer layer : layers) {
            delay = Math.min(delay, layer.emission().intervalTicks());
        }
        return Math.max(1, delay);
    }

    private void emitParticles(State state, GlossConfig.RealDrops config) {
        if (!plugin.runtime().cfg().particles().enabled() || config.particleLayers().isEmpty()) {
            return;
        }
        Location itemOrigin = state.item.getLocation().clone();
        boolean hasLabel = state.label != null
            && (!state.labelText.isEmpty() || !state.labelAuthoredText.isEmpty());
        long tick = System.currentTimeMillis() / 50L;
        boolean itemParticles = false;
        boolean labelParticles = false;
        for (ParticleLayer layer : config.particleLayers()) {
            if (isLabelParticleScope(layer.target().scope())) {
                labelParticles |= hasLabel;
            } else {
                itemParticles = true;
            }
        }
        if (!itemParticles && !labelParticles) {
            return;
        }
        Location labelOrigin = itemOrigin.clone().add(0.0D, config.labels().yOffset(), 0.0D);
        ParticleEmission emission = new ParticleEmission(state, itemOrigin, labelOrigin,
            state.labelAuthoredText, state.labelText, hasLabel, config, tick,
            state.labelPersonalized || TextPipeline.viewerSpecific(state.labelAuthoredText),
            state.labelRenderer, new AtomicReference<>());
        double range = 0.0D;
        for (ParticleLayer layer : config.particleLayers()) {
            range = Math.max(range, layer.viewDistance());
        }
        if (itemParticles) {
            plugin.runtime().holograms().forEachNearbyViewer(itemOrigin, range * range,
                viewer -> plugin.runtime().scheduler().runEntity(viewer,
                    () -> emitParticlesForViewer(emission, viewer, false)));
        }
        if (labelParticles) {
            plugin.runtime().holograms().forEachNearbyViewer(labelOrigin, range * range,
                viewer -> plugin.runtime().scheduler().runEntity(viewer,
                    () -> emitParticlesForViewer(emission, viewer, true)));
        }
    }

    /**
     * The rendered label and its glyph layout only depend on the viewer when the authored text has a
     * viewer-specific token. Otherwise the first viewer of an emitting tick builds them and every
     * other viewer of that tick reuses them; a duplicate build under a race yields the same value.
     */
    private ParticleLabel sharedParticleLabel(ParticleEmission emission) {
        ParticleLabel shared = emission.shared().get();
        if (shared != null) {
            return shared;
        }
        ParticleText.Rendered label = emission.renderer() != null ? DropNameService.particleText(emission.renderer().apply(null)) : emission.authoredLabel().isEmpty()
            ? new ParticleText.Rendered(emission.renderedLabel(), List.of())
            : plugin.runtime().text().renderLegacyParticleText(null, emission.authoredLabel());
        shared = new ParticleLabel(label, particleTargets(emission, label));
        emission.shared().set(shared);
        return shared;
    }

    private List<List<ParticleRect>> particleTargets(ParticleEmission emission, ParticleText.Rendered label) {
        List<ParticleLayer> layers = emission.config().particleLayers();
        List<List<ParticleRect>> targets = new ArrayList<>(layers.size());
        for (ParticleLayer layer : layers) {
            targets.add(realDropTargets(layer, label, emission.config(), emission.hasLabel()));
        }
        return List.copyOf(targets);
    }

    private void emitParticlesForViewer(ParticleEmission emission, Player viewer, boolean labelScope) {
        if (emission.state().closed || !viewer.isOnline()
            || !audienceVisible(emission.state(), viewer)) {
            return;
        }
        Location location = viewer.getLocation();
        Location anchor = emission.itemOrigin();
        if (location.getWorld() != anchor.getWorld() || plugin.runtime().governor().tier(viewer,
            VisibilityGovernor.Surface.DROP, location.distanceSquared(anchor)) != VisibilityGovernor.Tier.FULL) {
            return;
        }
        GlossConfig.RealDrops config = emission.config();
        List<ParticleLayer> layers = config.particleLayers();
        boolean due = false;
        for (ParticleLayer layer : layers) {
            if (isLabelParticleScope(layer.target().scope()) == labelScope
                && plugin.runtime().particles().isDue(viewer, emission.state(), layer, emission.tick())) {
                due = true;
                break;
            }
        }
        if (!due) {
            return;
        }
        ParticleLabel shared = emission.viewerText() ? null : sharedParticleLabel(emission);
        ParticleText.Rendered label = shared == null
            ? emission.renderer() == null
                ? plugin.runtime().text().renderLegacyParticleText(viewer, emission.authoredLabel())
                : DropNameService.particleText(emission.renderer().apply(viewer))
            : shared.label();
        Location origin = labelScope ? emission.labelOrigin() : emission.itemOrigin();
        ParticleFrame frame = labelScope
            ? TextDisplayStyle.particleFrame(origin, viewer.getEyeLocation(),
                HologramPresentation.identity(), config.labels().style().billboard())
            : billboardFrame(viewer, origin);
        for (int index = 0; index < layers.size(); index++) {
            ParticleLayer layer = layers.get(index);
            String scope = layer.target().scope();
            if (isLabelParticleScope(scope) != labelScope
                || !plugin.runtime().particles().isDue(viewer, emission.state(), layer, emission.tick())) {
                continue;
            }
            List<ParticleRect> targets = shared == null
                ? realDropTargets(layer, label, config, emission.hasLabel())
                : shared.targets().get(index);
            if (!scope.equals("local") && targets.isEmpty()) {
                continue;
            }
            plugin.runtime().particles().emit(viewer, emission.state(), frame, layer, targets, emission.tick());
        }
    }

    private static boolean isLabelParticleScope(String scope) {
        return scope.equals("label") || scope.equals("text") || scope.equals("line") || scope.equals("span");
    }

    private List<ParticleRect> realDropTargets(ParticleLayer layer, ParticleText.Rendered label,
                                                GlossConfig.RealDrops config, boolean hasLabel) {
        String scope = layer.target().scope();
        float modelScale = Math.max(config.scale().defaultScale(),
            Math.max(config.scale().flatItems(), config.scale().thinBlocks()));
        if (scope.equals("projection")) {
            double labelHeight = hasLabel ? config.labels().yOffset() + config.labels().style().scaleY() * 0.26D : 0.0D;
            return List.of(new ParticleRect(0.0D, labelHeight / 2.0D, 0.0D,
                Math.max(modelScale, hasLabel
                    ? ParticleTextLayout.textBounds(label.text(), config.labels().style().scaleX()).width()
                    : 0.0D),
                Math.max(modelScale, labelHeight), modelScale));
        }
        if (scope.equals("model")) {
            return List.of(new ParticleRect(0.0D, modelScale / 2.0D, 0.0D,
                modelScale, modelScale, modelScale));
        }
        if (scope.equals("label") || scope.equals("text")) {
            return scaledLabelBounds(List.of(ParticleTextLayout.textBounds(label.text(), 1D)), config.labels().style());
        }
        if (scope.equals("line")) {
            List<ParticleRect> lines = ParticleTextLayout.lineBounds(label.text(), 1D);
            int index = layer.target().line() - 1;
            return index < lines.size() ? scaledLabelBounds(List.of(lines.get(index)), config.labels().style()) : List.of();
        }
        if (scope.equals("span")) {
            boolean perLetter = layer.geometry().type().equals("letterBounds")
                || layer.geometry().type().equals("glyphOutline")
                || layer.geometry().type().equals("glyphFill");
            return scaledLabelBounds(ParticleTextLayout.bounds(label, layer.target().name(), 1D, perLetter), config.labels().style());
        }
        return List.of();
    }

    private static List<ParticleRect> scaledLabelBounds(List<ParticleRect> bounds, IconDisplayStyle style) {
        List<ParticleRect> scaled = new ArrayList<>(bounds.size());
        for (ParticleRect bound : bounds) {
            scaled.add(new ParticleRect(bound.centerX() * style.scaleX(), bound.centerY() * style.scaleY(),
                bound.centerZ() * style.scaleZ(), Math.min(256D, bound.width() * style.scaleX()),
                Math.min(256D, bound.height() * style.scaleY()), Math.min(256D, bound.depth() * style.scaleZ())));
        }
        return List.copyOf(scaled);
    }

    private static ParticleFrame billboardFrame(Player viewer, Location origin) {
        Vector front = viewer.getEyeLocation().toVector().subtract(origin.toVector());
        if (front.lengthSquared() < 1.0E-12D) {
            front = new Vector(0.0D, 0.0D, 1.0D);
        }
        front.normalize();
        Vector referenceUp = Math.abs(front.getY()) > 0.999D
            ? new Vector(0.0D, 0.0D, 1.0D)
            : new Vector(0.0D, 1.0D, 0.0D);
        Vector right = front.clone().crossProduct(referenceUp).normalize();
        Vector up = right.clone().crossProduct(front).normalize();
        return new ParticleFrame(origin, right, up, front.clone().multiply(-1.0D));
    }

    private void reconcileAudience(State state) {
        RealDropConditionPlan.Selection selection = state.selection;
        if (state.closed) {
            return;
        }
        GlossConfig.RealDrops config = selection.style().config();
        double range = Math.max(config.limits().viewRange(), (config.labels().style().viewRange() * 64.0D));
        List<Display> displays = visibleDisplays(state);
        int revision = state.visualsRevision;
        long tick = System.currentTimeMillis() / 50L;
        Location anchor = state.item.getLocation();
        Set<UUID> current = new HashSet<>();
        plugin.runtime().holograms().forEachViewerWithinBox(anchor, range, viewer -> {
            current.add(viewer.getUniqueId());
            if (!state.audience.refreshRequired(viewer.getUniqueId(), revision, tick)) {
                return;
            }
            dispatchAudience(state, selection, viewer, displays, revision, tick, anchor);
        });
        ProjectionViewAccess views = projectionViews;
        if (views != null) {
            Map<UUID, Double> projected = views.viewers(anchor.getWorld().getUID(),
                anchor.getX(), anchor.getY(), anchor.getZ(), range);
            for (UUID viewerId : projected.keySet()) {
                if (!current.add(viewerId) || !state.audience.refreshRequired(viewerId, revision, tick)) {
                    continue;
                }
                Player viewer = plugin.getServer().getPlayer(viewerId);
                if (viewer != null) {
                    dispatchAudience(state, selection, viewer, displays, revision, tick, anchor);
                }
            }
        }
        for (UUID viewerId : state.audience.viewers()) {
            if (current.contains(viewerId)) {
                continue;
            }
            Player viewer = plugin.getServer().getPlayer(viewerId);
            if (viewer == null) {
                state.displayBudget.forget(viewerId);
                state.audience.forget(viewerId);
                continue;
            }
            plugin.runtime().scheduler().runEntity(viewer, () -> {
                state.displayBudget.hide(viewer);
                restoreItemForViewer(state, viewer);
                state.audience.forget(viewerId);
            });
        }
    }

    /**
     * The audience condition reads the viewer, so it is evaluated on the viewer's own thread. On a
     * server without regionised threading the drop poll already runs on that same thread.
     */
    private void dispatchAudience(State state, RealDropConditionPlan.Selection selection, Player viewer,
                                  List<Display> displays, int revision, long tick, Location anchor) {
        if (!detachedRegionizedDisplays) {
            applyAudience(state, selection, viewer, displays, revision, tick, anchor);
            return;
        }
        plugin.runtime().scheduler().runEntity(viewer,
            () -> applyAudience(state, selection, viewer, displays, revision, tick, anchor));
    }

    private void applyAudience(State state, RealDropConditionPlan.Selection selection, Player viewer,
                               List<Display> displays, int revision, long tick, Location anchor) {
        if (state.closed || !viewer.isOnline()) {
            return;
        }
        Location location = viewer.getLocation();
        ProjectionViewAccess views = projectionViews;
        double projectedDistance = views == null ? Double.POSITIVE_INFINITY
            : views.distanceSquared(viewer.getUniqueId(), anchor.getWorld().getUID(),
                anchor.getX(), anchor.getY(), anchor.getZ());
        double distance = audienceDistanceSquared(location, anchor, projectedDistance);
        boolean eligible = !hiddenOnBedrock(viewer) && selection.visibleTo(plugin, viewer)
            && Double.isFinite(distance)
            && plugin.runtime().governor().tier(viewer, VisibilityGovernor.Surface.DROP, distance)
                != VisibilityGovernor.Tier.CULLED;
        boolean visible;
        if (eligible) {
            visible = state.displayBudget.show(viewer, displays);
        } else {
            state.displayBudget.hide(viewer);
            visible = false;
        }
        if (state.audience.changed(viewer.getUniqueId(), visible, revision)) {
            if (visible) {
                RegionVisibility.apply(plugin, viewer, state.item, () -> audienceVisible(state, viewer),
                    () -> viewer.hideEntity(plugin, state.item));
            } else {
                restoreItemForViewer(state, viewer);
            }
        }
        state.audience.applied(viewer.getUniqueId(), visible, revision, tick);
    }

    static double audienceDistanceSquared(Location viewer, Location anchor, double projectedDistance) {
        double physicalDistance = viewer.getWorld() == anchor.getWorld()
            ? viewer.distanceSquared(anchor) : Double.POSITIVE_INFINITY;
        double virtualDistance = Double.isFinite(projectedDistance) && projectedDistance >= 0.0D
            ? projectedDistance : Double.POSITIVE_INFINITY;
        return Math.min(physicalDistance, virtualDistance);
    }

    /** The decision the label hologram and the particle emitters read; never a fresh dispatch. */
    private boolean audienceVisible(State state, Player viewer) {
        if (hiddenOnBedrock(viewer)) {
            return false;
        }
        return Boolean.TRUE.equals(state.audience.visibility(viewer.getUniqueId()));
    }

    /**
     * Item and text displays do not render on Bedrock, so those viewers keep the vanilla dropped
     * item instead of an invisible presentation.
     */
    private boolean hiddenOnBedrock(Player viewer) {
        BedrockPolicy policy = BedrockPolicy.of(plugin);
        return policy != null && policy.hides(BedrockSurface.DROP, viewer);
    }

    /** A viewer that quit or changed world keeps none of this drop's applied state. */
    void forgetViewer(UUID viewerId) {
        for (State state : states.values()) {
            state.displayBudget.forget(viewerId);
            state.audience.forget(viewerId);
        }
    }

    private static List<Display> visibleDisplays(State state) {
        List<Display> view = state.visualsView;
        if (view == null) {
            view = List.copyOf(state.visuals);
            state.visualsView = view;
        }
        return view;
    }

    private void restoreItemForViewer(State state, Player viewer) {
        RegionVisibility.apply(plugin, viewer, state.item, () -> {
            State current = states.get(state.itemId);
            return current == null || !audienceVisible(current, viewer);
        }, () -> {
            if (state.restoreVisibleByDefault) {
                viewer.showEntity(plugin, state.item);
            } else {
                viewer.hideEntity(plugin, state.item);
            }
        });
    }

    private void restoreAudience(State state) {
        if (state.audience.isEmpty()) {
            return;
        }
        for (UUID viewerId : state.audience.viewers()) {
            Player viewer = plugin.getServer().getPlayer(viewerId);
            if (viewer == null) {
                continue;
            }
            plugin.runtime().scheduler().runEntity(viewer, () -> restoreItemForViewer(state, viewer));
        }
        state.audience.clear();
    }

    private void scheduleTeardown(State state) {
        boolean accepted = FoliaScheduler.runEntity(plugin, state.item,
            () -> teardownOwned(state), 0L, () -> retire(state));
        if (!accepted) {
            retire(state);
        }
    }

    private void teardownOwned(State state) {
        if (!state.destroyed.compareAndSet(false, true)) {
            return;
        }
        boolean current = states.remove(state.item.getUniqueId(), state);
        state.closed = true;
        state.displayBudget.close();
        restoreAudience(state);
        release(state.chunkKey, state.reserved);
        state.reserved = 0;
        state.admission.close();
        removeAuthoredLight(state);
        releaseAuthoredPhysics(state, false);
        restoreGravity(state);
        for (Display display : state.visuals) {
            removeEntity(display);
        }
        state.visuals.clear();
        if (state.label != null) {
            state.label.destroy();
            state.label = null;
        }
        if (current && state.item.isValid()) {
            DisplayVisibility.setVisibleByDefault(state.item, state.restoreVisibleByDefault);
            state.item.setCustomNameVisible(state.restoreNameVisible && state.item.getCustomName() != null);
            clearMarkers(state.item);
        }
    }

    private void retire(State state) {
        if (!state.destroyed.compareAndSet(false, true)) {
            return;
        }
        states.remove(state.itemId, state);
        state.closed = true;
        state.displayBudget.close();
        restoreAudience(state);
        release(state.chunkKey, state.reserved);
        state.reserved = 0;
        state.admission.close();
        removeAuthoredLight(state);
        for (Display display : state.visuals) {
            removeEntity(display);
        }
        if (state.label != null) {
            state.label.destroy();
        }
    }

    private void healOwned(Item item) {
        removeOwnedPassengers(item);
        if (!item.getPersistentDataContainer().has(markerKey, PersistentDataType.BOOLEAN)) {
            return;
        }
        Boolean restoreVisibility = item.getPersistentDataContainer().get(restoreVisibilityKey, PersistentDataType.BOOLEAN);
        Boolean restoreName = item.getPersistentDataContainer().get(restoreNameKey, PersistentDataType.BOOLEAN);
        DisplayVisibility.setVisibleByDefault(item, restoreVisibility == null || restoreVisibility);
        item.setCustomNameVisible(Boolean.TRUE.equals(restoreName) && item.getCustomName() != null);
        clearMarkers(item);
    }

    private void removeOwnedPassengers(Item item) {
        String ownerId = item.getUniqueId().toString();
        for (Entity passenger : List.copyOf(item.getPassengers())) {
            String markedOwner = passenger.getPersistentDataContainer().get(ownerKey, PersistentDataType.STRING);
            if (!ownerId.equals(markedOwner)) {
                continue;
            }
            item.removePassenger(passenger);
            removeEntity(passenger);
        }
    }

    private void clearMarkers(Item item) {
        item.getPersistentDataContainer().remove(markerKey);
        item.getPersistentDataContainer().remove(restoreNameKey);
        item.getPersistentDataContainer().remove(restoreVisibilityKey);
    }

    private boolean eligible(Item item, GlossConfig.RealDrops config) {
        if (!item.isValid() || item.isDead()) {
            return false;
        }
        if (containsIgnoreCase(config.filters().disabledWorlds(), item.getWorld().getName())) {
            return false;
        }
        Material material = item.getItemStack().getType();
        if (material == Material.AIR || containsIgnoreCase(
            config.filters().materialBlacklist(), material.name())) {
            return false;
        }
        return !config.filters().onlyPlayerDrops() || item.getThrower() != null;
    }

    private Label effectiveLabel(Item item, Label requested) {
        Label supplied = requested == null ? Label.none() : requested;
        if (!supplied.lines().isEmpty()) {
            return supplied;
        }
        String customName = item.getCustomName();
        if (customName != null && item.isCustomNameVisible()) {
            return Label.rendered(customName);
        }
        return Label.none();
    }

    private int desiredVisualCount(ItemStack stack, GlossConfig.RealDrops config) {
        return RealDropModel.visualCount(stack.getAmount(), stack.getMaxStackSize(),
            config.limits().maxVisualsPerStack());
    }

    private static void setDisplayContent(Display display, ItemStack stack) {
        if (display instanceof ItemDisplay itemDisplay) {
            ItemStack shown = stack.clone();
            shown.setAmount(1);
            itemDisplay.setItemStack(shown);
            return;
        }
        if (display instanceof BlockDisplay blockDisplay) {
            blockDisplay.setBlock(stack.getType().createBlockData());
            return;
        }
        throw new IllegalArgumentException("Unsupported real-drop display type " + display.getType());
    }

    static boolean usesBlockDisplay(RealDropModel.ModelKind kind) {
        return kind != RealDropModel.ModelKind.FLAT;
    }

    private boolean presentationOwned(State state) {
        Display carrier = carrierOrNull(state);
        if (carrier == null || !plugin.runtime().scheduler().isOwnedByCurrentRegion(carrier)) {
            return false;
        }
        if (!detachedRegionizedDisplays) {
            return true;
        }
        for (Display display : state.visuals) {
            if (display.isValid() && !plugin.runtime().scheduler().isOwnedByCurrentRegion(display)) {
                return false;
            }
        }
        return true;
    }

    private void moveCarrier(State state, int interpolationTicks) {
        Display carrier = carrierOrNull(state);
        if (carrier == null) {
            return;
        }
        Location destination = state.item.getLocation().clone();
        if (!carrierPositionChanged(state.carrierPositionKnown, state.settled,
            destination.getX(), destination.getY(), destination.getZ(),
            state.lastCarrierX, state.lastCarrierY, state.lastCarrierZ)) {
            return;
        }
        state.carrierPositionKnown = true;
        state.lastCarrierX = destination.getX();
        state.lastCarrierY = destination.getY();
        state.lastCarrierZ = destination.getZ();
        int duration = Math.max(0, Math.min(interpolationTicks, 59));
        if (state.label != null) {
            state.label.teleport(destination.clone().add(0, state.selection.style().config().labels().yOffset(), 0));
        }
        if (detachedRegionizedDisplays) {
            for (Display display : state.visuals) {
                moveDisplay(display, destination, duration);
            }
            return;
        }
        moveDisplay(carrier, destination, duration);
    }

    private void moveDisplay(Display display, Location destination, int duration) {
        if (display == null) {
            return;
        }
        plugin.runtime().scheduler().runEntity(display, () -> {
            if (!display.isValid()) {
                return;
            }
            display.setTeleportDuration(duration);
            plugin.runtime().scheduler().teleport(display, destination);
        });
    }

    static boolean carrierPositionChanged(boolean positionKnown, boolean settled,
                                          double x, double y, double z,
                                          double lastX, double lastY, double lastZ) {
        if (!positionKnown) {
            return true;
        }
        double epsilon = settled
            ? SETTLED_CARRIER_POSITION_EPSILON
            : ACTIVE_CARRIER_POSITION_EPSILON;
        return Math.abs(x - lastX) > epsilon
            || Math.abs(y - lastY) > epsilon
            || Math.abs(z - lastZ) > epsilon;
    }

    static boolean usesPassengerCarrier(boolean detachedRegionizedDisplays) {
        return !detachedRegionizedDisplays;
    }

    static boolean presentationStillCurrent(
        boolean running,
        long currentGeneration,
        long createGeneration,
        boolean enabled
    ) {
        return running && enabled && currentGeneration == createGeneration;
    }

    private static Display carrier(State state) {
        Display carrier = carrierOrNull(state);
        if (carrier == null) {
            throw new IllegalStateException("Real-drop presentation has no display carrier");
        }
        return carrier;
    }

    private static Display carrierOrNull(State state) {
        return state.visuals.isEmpty() ? null : state.visuals.get(0);
    }

    private boolean moveReservation(State state, ChunkKey next, int maximum) {
        if (next.equals(state.chunkKey)) {
            return true;
        }
        if (!reserve(next, state.reserved, maximum)) {
            return false;
        }
        release(state.chunkKey, state.reserved);
        state.chunkKey = next;
        return true;
    }

    private boolean reserve(ChunkKey key, int count, int maximum) {
        if (count <= 0) {
            return true;
        }
        AtomicBoolean accepted = new AtomicBoolean();
        chunkUsage.compute(key, (ignored, used) -> {
            int current = used == null ? 0 : used;
            if (current + count > maximum) {
                return used;
            }
            accepted.set(true);
            return current + count;
        });
        return accepted.get();
    }

    private void release(ChunkKey key, int count) {
        if (key == null || count <= 0) {
            return;
        }
        chunkUsage.computeIfPresent(key, (ignored, used) -> used <= count ? null : used - count);
    }

    private static ChunkKey chunkKey(Location location) {
        World world = location.getWorld();
        return new ChunkKey(world.getUID(), location.getBlockX() >> 4, location.getBlockZ() >> 4);
    }

    private void removeEntity(Entity entity) {
        if (entity == null) {
            return;
        }
        Runnable removal = () -> {
            if (detachedRegionizedDisplays && FoliaScheduler.isStopping(plugin.getServer())) {
                return;
            }
            if (entity.isValid()) {
                entity.remove();
            }
        };
        if (plugin.runtime().scheduler().isOwnedByCurrentRegion(entity)) {
            removal.run();
            return;
        }
        FoliaScheduler.runEntity(plugin, entity, removal, 0L, () -> {
        });
    }

    private static boolean containsIgnoreCase(List<String> values, String expected) {
        for (String value : values) {
            if (value.equalsIgnoreCase(expected)) {
                return true;
            }
        }
        return false;
    }

    record Label(List<String> authoredLines, List<String> lines,
                 Function<Player, TemporaryHologram.RenderedText> renderer, boolean personalized) {
        Label {
            authoredLines = authoredLines == null ? List.of() : List.copyOf(authoredLines);
            lines = lines == null ? List.of() : List.copyOf(lines);
        }

        static Label none() {
            return new Label(List.of(), List.of(), null, false);
        }

        static Label rendered(String text) {
            return text == null || text.isEmpty() ? none() : new Label(List.of(), List.of(text), null, false);
        }

        String text() {
            return String.join("\n", lines);
        }

        String authoredText() {
            return String.join("\n", authoredLines);
        }
    }

    private static final class State {
        private final Item item;
        private final UUID itemId;
        private final long generation;
        private final List<Display> visuals;
        private final boolean restoreVisibleByDefault;
        private final boolean restoreGravity;
        private final long spawnNanos;
        private final double random;
        private final int[] appliedGlow;
        private final float[] appliedViewRange;
        private final int[] appliedLightLevel;
        private final Map<GlossConfig.RealDrops.AnimationTrigger, Long> eventTicks;
        private final RealDropAudienceMemo audience;
        private final AdmissionBudget.Lease admission;
        private final AtomicBoolean destroyed = new AtomicBoolean();

        private ChunkKey chunkKey;
        private List<Display> visualsView;
        private TemporaryHologram label;
        private int labelReserved;
        private String labelText = "";
        private String labelAuthoredText = "";
        private Function<Player, TemporaryHologram.RenderedText> labelRenderer;
        private boolean labelPersonalized;
        private RealDropModel.ModelKind modelKind;
        private RealDropAnimationState animation;
        private RealDropAnimationPlan.AnimationSample authoredSample;
        private Vector velocity;
        private Vector heldVelocity;
        private long animationAgeTicks;
        private long lastLightUpdateTick = Long.MIN_VALUE / 2L;
        private int reserved;
        private Material stackType;
        private int stackAmount;
        private int desiredVisuals;
        private int visualsRevision;
        private int missingVisualTicks;
        private int fullPollRemainingTicks;
        private int pendingElapsedTicks;
        private int lastPollDelayTicks;
        private int bounceRevision;
        private int blockLight;
        private int skyLight;
        private int environmentBlockX = Integer.MIN_VALUE;
        private int environmentBlockY = Integer.MIN_VALUE;
        private int environmentBlockZ = Integer.MIN_VALUE;
        private double lastItemX;
        private double lastItemZ;
        private double lastVelocityY;
        private double lastCarrierX;
        private double lastCarrierY;
        private double lastCarrierZ;
        private double height;
        private double surfaceY;
        private boolean restoreNameVisible;
        private boolean onGround;
        private boolean settled;
        private boolean inWater;
        private boolean inLava;
        private boolean carrierPositionKnown;
        private boolean gravityOverridden;
        private boolean animationPhysicsHeld;
        private LightKey lightBlock;
        private ChunkKey lightChunk;
        private int lightLevel;
        private volatile Label pendingLabel;
        private volatile boolean retryPending;
        private volatile RealDropConditionPlan.Selection selection;
        private volatile boolean closed;
        private ViewerDisplayBudget displayBudget;

        private State(Item item, long generation, ChunkKey chunkKey, int reserved,
                      boolean restoreVisibleByDefault, boolean restoreNameVisible, boolean restoreGravity,
                      AdmissionBudget.Lease admission, RealDropConditionPlan.Selection selection) {
            this.item = item;
            this.itemId = item.getUniqueId();
            this.generation = generation;
            this.chunkKey = chunkKey;
            this.reserved = reserved;
            this.restoreVisibleByDefault = restoreVisibleByDefault;
            this.restoreGravity = restoreGravity;
            this.restoreNameVisible = restoreNameVisible;
            this.admission = admission;
            this.selection = selection;
            this.visuals = new ArrayList<>();
            this.spawnNanos = System.nanoTime();
            this.random = RealDropScriptPlan.RealDropScriptContext.stableRandom(item.getUniqueId());
            this.appliedGlow = new int[MAX_VISUALS];
            this.appliedViewRange = new float[MAX_VISUALS];
            this.appliedLightLevel = new int[MAX_VISUALS];
            this.eventTicks = new EnumMap<>(GlossConfig.RealDrops.AnimationTrigger.class);
            this.audience = new RealDropAudienceMemo();
            Arrays.fill(this.appliedViewRange, -1.0F);
            Arrays.fill(this.appliedLightLevel, -1);
            this.velocity = new Vector();
            this.lastPollDelayTicks = 1;
        }
    }

    private record PhysicsResult(Vector velocity, boolean bounced) {
    }

    private record ParticleEmission(State state, Location itemOrigin, Location labelOrigin,
                                    String authoredLabel, String renderedLabel, boolean hasLabel,
                                    GlossConfig.RealDrops config, long tick, boolean viewerText,
                                    Function<Player, TemporaryHologram.RenderedText> renderer,
                                    AtomicReference<ParticleLabel> shared) {
    }

    private record ParticleLabel(ParticleText.Rendered label, List<List<ParticleRect>> targets) {
    }

    private record PresentationSample(
        double offsetX,
        double offsetY,
        double offsetZ,
        double rotationX,
        double rotationY,
        double rotationZ,
        double scaleX,
        double scaleY,
        double scaleZ,
        int glowArgb,
        boolean visible
    ) {
        boolean neutralTransform() {
            return offsetX == 0.0D && offsetY == 0.0D && offsetZ == 0.0D
                && rotationX == 0.0D && rotationY == 0.0D && rotationZ == 0.0D
                && scaleX == 1.0D && scaleY == 1.0D && scaleZ == 1.0D;
        }
    }

    private record ChunkKey(UUID worldId, int x, int z) {
    }

    private record LightKey(UUID worldId, int x, int y, int z) {
    }
}
