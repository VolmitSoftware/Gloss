package art.arcane.gloss.preview;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.api.IconDisplayStyle;
import art.arcane.gloss.api.HologramPresentation;
import art.arcane.gloss.hologram.PacketTextDecoration;
import art.arcane.gloss.hologram.TextDisplayStyle;
import net.kyori.adventure.text.serializer.legacy.LegacyComponentSerializer;
import art.arcane.gloss.GlossConfig;
import art.arcane.gloss.api.ParticleLayer;
import art.arcane.gloss.menu.DisplayEntityManager;
import art.arcane.gloss.menu.DisplayEntityGroup;
import art.arcane.gloss.service.VisibilityGovernor;
import art.arcane.gloss.particle.ParticleFrame;
import art.arcane.gloss.particle.ParticleRect;
import art.arcane.gloss.particle.ParticleText;
import art.arcane.gloss.particle.ParticleTextLayout;
import art.arcane.gloss.preview.doc.CompiledPreviewDocument;
import art.arcane.gloss.preview.doc.PreviewDocumentRegistry;
import art.arcane.gloss.preview.doc.PreviewStateContext;
import art.arcane.gloss.service.GlossTelemetry;
import art.arcane.gloss.util.common.DisplayEntity;
import art.arcane.gloss.util.common.PacketUtils;
import art.arcane.volmlib.util.scheduling.FoliaScheduler;
import art.arcane.volmlib.util.scheduling.SchedulerUtils;
import com.github.retrooper.packetevents.util.Vector3f;
import com.github.retrooper.packetevents.wrapper.PacketWrapper;
import net.kyori.adventure.text.Component;
import net.kyori.adventure.text.format.NamedTextColor;
import net.kyori.adventure.text.format.TextDecoration;
import org.bukkit.Location;
import org.bukkit.Material;
import org.bukkit.block.Block;
import org.bukkit.entity.Entity;
import org.bukkit.entity.Player;
import org.bukkit.inventory.Inventory;
import org.bukkit.inventory.ItemStack;
import org.bukkit.util.Vector;

import java.util.ArrayList;
import java.util.List;
import java.util.Objects;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicReference;

public final class ContainerPreview {

  private static final double VANILLA_TEXT_BLOCKS_PER_PIXEL = 1.0 / 40.0;
  private static final int LAYOUT_PIXELS_PER_BLOCK = 160;
  private static final double SPACE_BACKGROUND_WIDTH_PX = 5.0;
  private static final double SPACE_BACKGROUND_HEIGHT_PX = 10.0;
  private static final double BACKGROUND_CENTER_X_PX = 0.5;
  private static final double BACKGROUND_HALF_HEIGHT_PX = 5.0;
  private static final double TEXT_CENTER_X_PX = 1.0;
  private static final double TEXT_HALF_HEIGHT_PX = 4.5;
  private static final double LABEL_LINE_PX = 9.0;
  private static final double DEPTH_FRACTION_PER_UNIT = 0.04;
  private static final double MIN_DEPTH_SHRINK = 0.5;
  private static final double ITEM_Z_OFFSET = 1.5;
  private static final double COUNT_Z_OFFSET = 3.0;

  private static final int ITEM_PX = 15;
  private static final byte BILLBOARD_FIXED = 0;
  private static final byte ITEM_DISPLAY_CONTEXT = 8;
  private static final byte TEXT_FLAGS = 0;
  private static final byte TEXT_OPACITY_VISIBLE = (byte) 0xFF;
  private static final byte TEXT_OPACITY_HIDDEN = 0;

  private static final double COMFORT_DISTANCE = 1.5;
  private static final double HALF_BLOCK = 0.5;
  private static final double EDGE_MARGIN = 0.12;
  private static final double MIN_DISTANCE = 0.12;
  private static final double MIN_SCALE_FACTOR = 0.08;
  private static final double SCALE_EPSILON = 0.02;

  /**
   * How far the eye may drift from the pose the card was placed at before it is placed again. A
   * card anchored to the eye moves with every mouse sample, and a sub-centimetre shift is not a
   * pixel on screen — it is only packets.
   */
  private static final double POSE_TRANSLATION_DEADBAND = 0.02;
  private static final double POSE_TRANSLATION_DEADBAND_SQUARED = POSE_TRANSLATION_DEADBAND * POSE_TRANSLATION_DEADBAND;
  private static final float POSE_ROTATION_DEADBAND_DEGREES = 0.5F;

  /**
   * How long a client eases a preview element into a teleport it has just received. The card hangs
   * off the viewer's eye, so it must be caught up by the time the next tick's teleport arrives —
   * anything longer is a standing lag behind the crosshair, not smoothing. One tick is what turns
   * the 20 Hz teleport stream into continuous motion on a high-refresh client without the card ever
   * trailing the camera by more than the tick it is already a tick behind.
   */
  private static final int TELEPORT_INTERPOLATION_TICKS = 1;

  private final Player player;
  private final DisplayEntityGroup displayGroup;
  private final Block block;
  private final Entity entity;
  private final Vector targetCenter;
  private List<PreviewElement> elements;
  private final List<ParticleLayer> particleLayers;
  private final Object particleSource = new Object();
  private final boolean showsContents;
  private volatile List<Rendered> rendered = List.of();
  private double documentScale = 0.65D;
  private double viewDistance = 10.0D;
  private int contentRefreshTicks = 4;
  private int accessCheckTicks = 10;
  private CompiledPreviewDocument document;
  private PreviewStateContext context;
  private CompiledPreviewDocument.Visibility visibility;
  private final AtomicReference<Layout> pendingLayout = new AtomicReference<>();

  private Location anchor;
  private Location eye;
  private Vector right = new Vector(1, 0, 0);
  private Vector up = new Vector(0, 1, 0);
  private double anchorDistance = COMFORT_DISTANCE;
  private float planeYaw;
  private float planePitch;
  private double scaleTarget = 1.0;
  private double appliedScale = 1.0;
  private int ticks;
  private final AtomicBoolean refreshScheduled = new AtomicBoolean();
  private volatile boolean accessStateMatches = true;
  private boolean open;
  private boolean visualsShown;

  private int viewerScaleRevision = Integer.MIN_VALUE;
  private float viewerScale = 1F;
  private boolean viewerHidden;

  private boolean posePinned;
  private double poseEyeX;
  private double poseEyeY;
  private double poseEyeZ;
  private float poseYaw;
  private float posePitch;
  private double poseScale;

  private ContainerPreview(Player player, Block block, Entity entity, Vector targetCenter,
                           List<PreviewElement> elements, List<ParticleLayer> particleLayers,
                           boolean showsContents) {
    this.player = player;
    this.displayGroup = DisplayEntityManager.group(player, VisibilityGovernor.Surface.PREVIEW);
    this.block = block;
    this.entity = entity;
    this.targetCenter = targetCenter;
    this.elements = elements;
    this.particleLayers = particleLayers;
    this.showsContents = showsContents;
    this.rendered = prepareLayout(elements).rendered();
  }

  private Layout prepareLayout(List<PreviewElement> elements) {
    List<Rendered> prepared = new ArrayList<>(elements.size());
    for (PreviewElement element : elements) {
      Rendered r = new Rendered(element);
      seed(r);
      prepared.add(r);
    }
    return new Layout(elements, List.copyOf(prepared));
  }

  private void trackVisibility(CompiledPreviewDocument document, PreviewStateContext context) {
    documentScale = document.scale();
    viewDistance = document.viewDistance();
    contentRefreshTicks = document.contentRefreshTicks();
    accessCheckTicks = document.accessCheckTicks();
    if (document.hasDynamicVisibility()) {
      this.document = document;
      this.context = context;
      this.visibility = document.visibility(context);
    }
  }

  public static ContainerPreview forBlock(Block block, Player player) {
    PreviewDocumentRegistry registry = registry();
    if (registry == null) {
      return null;
    }
    CompiledPreviewDocument.Resolved resolved = registry.forBlock(block.getType());
    if (resolved == null) {
      return null;
    }
    PreviewStateContext context = PreviewStateContext.forBlock(block, player, resolved.vars());
    List<PreviewElement> elements = resolved.doc().build(context);
    if (elements.isEmpty() && !resolved.doc().hasDynamicVisibility()) {
      return null;
    }
    Vector center = block.getLocation().toVector().add(new Vector(0.5, 0.5, 0.5));
    ContainerPreview preview = new ContainerPreview(player, block, null, center, elements, resolved.doc().particleLayers(), true);
    preview.trackVisibility(resolved.doc(), context);
    return preview;
  }

  public static ContainerPreview forEnderChest(Block block, Player player, Vector center) {
    PreviewDocumentRegistry registry = registry();
    if (registry == null) {
      return null;
    }
    CompiledPreviewDocument.Resolved resolved = registry.special(PreviewDocumentRegistry.SPECIAL_ENDER_CHEST);
    if (resolved == null) {
      return null;
    }
    PreviewStateContext context = PreviewStateContext.forWorld(block.getWorld(), player, player.getEnderChest(), resolved.vars());
    List<PreviewElement> elements = resolved.doc().build(context);
    if (elements.isEmpty() && !resolved.doc().hasDynamicVisibility()) {
      return null;
    }
    ContainerPreview preview = new ContainerPreview(player, block, null, center, elements, resolved.doc().particleLayers(), true);
    preview.trackVisibility(resolved.doc(), context);
    return preview;
  }

  public static ContainerPreview forEntity(Entity entity, Player player) {
    PreviewDocumentRegistry registry = registry();
    if (registry == null) {
      return null;
    }
    CompiledPreviewDocument.Resolved resolved = registry.forEntity(entity);
    if (resolved == null) {
      return null;
    }
    PreviewStateContext context = PreviewStateContext.forEntity(entity, player, resolved.vars());
    List<PreviewElement> elements = resolved.doc().build(context);
    if (elements.isEmpty() && !resolved.doc().hasDynamicVisibility()) {
      return null;
    }
    Vector center = entity.getLocation().toVector().add(new Vector(0, Math.max(0.35, entity.getHeight() * 0.5), 0));
    ContainerPreview preview = new ContainerPreview(player, null, entity, center, elements, resolved.doc().particleLayers(), true);
    preview.trackVisibility(resolved.doc(), context);
    return preview;
  }

  public static ContainerPreview locked(Block block, Player player) {
    PreviewDocumentRegistry registry = registry();
    CompiledPreviewDocument.Resolved resolved = registry == null ? null : registry.special(PreviewDocumentRegistry.SPECIAL_LOCKED);
    if (resolved == null) {
      return null;
    }
    PreviewStateContext context = PreviewStateContext.forWorld(block.getWorld(), player, null, resolved.vars());
    List<PreviewElement> elements = resolved.doc().build(context);
    if (elements.isEmpty() && !resolved.doc().hasDynamicVisibility()) {
      return null;
    }
    Vector center = block.getLocation().toVector().add(new Vector(0.5D, 0.5D, 0.5D));
    ContainerPreview preview = new ContainerPreview(player, block, null, center, elements, resolved.doc().particleLayers(), false);
    preview.trackVisibility(resolved.doc(), context);
    return preview;
  }

  public static ContainerPreview locked(Entity entity, Player player) {
    PreviewDocumentRegistry registry = registry();
    CompiledPreviewDocument.Resolved resolved = registry == null ? null : registry.special(PreviewDocumentRegistry.SPECIAL_LOCKED);
    if (resolved == null) {
      return null;
    }
    PreviewStateContext context = PreviewStateContext.forWorld(entity.getWorld(), player, null, resolved.vars());
    List<PreviewElement> elements = resolved.doc().build(context);
    if (elements.isEmpty() && !resolved.doc().hasDynamicVisibility()) {
      return null;
    }
    Vector center = entity.getLocation().toVector().add(new Vector(0, Math.max(0.35D, entity.getHeight() * 0.5D), 0));
    ContainerPreview preview = new ContainerPreview(player, null, entity, center, elements, resolved.doc().particleLayers(), false);
    preview.trackVisibility(resolved.doc(), context);
    return preview;
  }

  /** Null before the plugin has enabled, which is the one window a preview can be requested in. */
  private static PreviewDocumentRegistry registry() {
    Gloss plugin = Gloss.instance;
    return plugin == null ? null : plugin.runtime().getPreviewRegistry();
  }

  public boolean canView() {
    return ContainerPreviewAccess.isEnabled()
        && player.getEyeLocation().toVector().distanceSquared(targetCenter) <= Math.pow(viewDistance + 0.9D, 2)
        && accessStateMatches
        && (!showsContents || ContainerPreviewAccess.canView(player));
  }

  public boolean matchesBlock(Block lookingAt) {
    return block != null && lookingAt != null && lookingAt.equals(block);
  }

  public boolean matchesEntity(Entity lookingAt) {
    return entity != null && lookingAt != null && entity.isValid() && lookingAt.getUniqueId().equals(entity.getUniqueId());
  }

  public void open() {
    displayGroup.batch(this::openDisplays);
  }

  private void openDisplays() {
    refreshViewerScale();
    recomputeAnchor();
    appliedScale = scaleTarget;
    if (!viewerHidden && !rendered.isEmpty()) {
      for (Rendered r : rendered) {
        spawn(r);
      }
      pinPose();
      visualsShown = true;
    }
    open = true;
  }

  public boolean tick() {
    displayGroup.begin();
    try {
      return tickDisplays();
    } finally {
      displayGroup.end();
    }
  }

  private boolean tickDisplays() {
    if (!open || !canView()) {
      return false;
    }
    boolean checkAccess = ticks % accessCheckTicks == 0;
    boolean refreshContents = (showsContents || document != null) && ticks % contentRefreshTicks == 0;
    ticks++;
    if (checkAccess || refreshContents) {
      scheduleRefresh(checkAccess);
    }
    refreshViewerScale();
    recomputeAnchor();
    VisibilityGovernor governor = Gloss.instance == null ? null : Gloss.instance.runtime().governor();
    VisibilityGovernor.Tier tier = governor == null ? VisibilityGovernor.Tier.FULL
        : governor.tier(player, VisibilityGovernor.Surface.PREVIEW,
            player.getEyeLocation().toVector().distanceSquared(targetCenter));
    displayGroup.culled(tier == VisibilityGovernor.Tier.CULLED);
    applyPendingLayout();
    boolean shouldShow = !viewerHidden && !rendered.isEmpty();
    if (shouldShow != visualsShown) {
      if (shouldShow) {
        appliedScale = scaleTarget;
        for (Rendered r : rendered) {
          spawn(r);
        }
        pinPose();
      } else {
        despawnVisuals();
      }
      visualsShown = shouldShow;
    }
    if (!visualsShown) {
      return true;
    }
    if (tier == VisibilityGovernor.Tier.FULL && displayGroup.visible()) {
      emitParticles();
    }
    boolean scaleDirty = Math.abs(scaleTarget - appliedScale) > appliedScale * SCALE_EPSILON;
    if (scaleDirty) {
      appliedScale = scaleTarget;
    }
    boolean poseMoved = poseMoved();
    List<PacketWrapper<?>> teleports = poseMoved ? new ArrayList<>(rendered.size() * 3) : null;
    for (Rendered r : rendered) {
      if (teleports != null) {
        reposition(r, teleports);
      }
      if (scaleDirty) {
        rescale(r);
      }
      applyDynamic(r);
    }
    if (teleports != null && !teleports.isEmpty()) {
      PacketUtils.send(player, teleports);
    }
    return true;
  }

  private void emitParticles() {
    if (particleLayers.isEmpty() || anchor == null || eye == null) {
      return;
    }
    Vector back = anchor.toVector().subtract(eye.toVector());
    if (back.lengthSquared() < 1.0E-12D) {
      back = new Vector(0.0D, 0.0D, 1.0D);
    }
    ParticleFrame frame = new ParticleFrame(anchor, right, up, back);
    long tick = System.currentTimeMillis() / 50L;
    for (ParticleLayer layer : particleLayers) {
      if (!Gloss.instance.runtime().particles().isDue(player, particleSource, layer, tick)) {
        continue;
      }
      List<ParticleRect> targets = previewTargets(layer);
      if (!layer.target().scope().equals("local") && targets.isEmpty()) {
        continue;
      }
      Gloss.instance.runtime().particles().emit(player, particleSource, frame, layer, targets, tick);
    }
  }

  private List<ParticleRect> previewTargets(ParticleLayer layer) {
    String scope = layer.target().scope();
    if (scope.equals("projection")) {
      ParticleRect bounds = projectionBounds();
      return bounds == null ? List.of() : List.of(bounds);
    }
    List<ParticleRect> targets = new ArrayList<>();
    for (int index = 0; index < elements.size(); index++) {
      PreviewElement element = elements.get(index);
      if (scope.equals("component")) {
        if (layer.target().component().equals("element-" + index)) {
          targets.add(elementBounds(element));
        }
        continue;
      }
      if (!(element instanceof PreviewElement.Label label)) {
        continue;
      }
      ParticleText.Rendered renderedText = label.particleText().get();
      List<ParticleRect> labelTargets = labelTargets(layer, renderedText);
      double x = label.x() * pixel();
      double y = label.y() * pixel();
      double z = label.z() * pixel();
      for (ParticleRect target : labelTargets) {
        targets.add(new ParticleRect(target.centerX() + x, target.centerY() + y,
            target.centerZ() + z, target.width(), target.height(), target.depth()));
      }
    }
    return List.copyOf(targets);
  }

  private List<ParticleRect> labelTargets(ParticleLayer layer, ParticleText.Rendered renderedText) {
    String scope = layer.target().scope();
    if (scope.equals("label") || scope.equals("text")) {
      return List.of(ParticleTextLayout.textBounds(renderedText.text(), baseTextScale()));
    }
    if (scope.equals("line")) {
      List<ParticleRect> lines = ParticleTextLayout.lineBounds(renderedText.text(), baseTextScale());
      int index = layer.target().line() - 1;
      return index < lines.size() ? List.of(lines.get(index)) : List.of();
    }
    if (scope.equals("span")) {
      boolean perLetter = layer.geometry().type().equals("letterBounds")
          || layer.geometry().type().equals("glyphOutline")
          || layer.geometry().type().equals("glyphFill");
      return ParticleTextLayout.bounds(renderedText, layer.target().name(), baseTextScale(), perLetter);
    }
    return List.of();
  }

  private ParticleRect projectionBounds() {
    if (elements.isEmpty()) {
      return null;
    }
    ParticleRect first = elementBounds(elements.getFirst());
    double minimumX = first.centerX() - first.width() / 2.0D;
    double maximumX = first.centerX() + first.width() / 2.0D;
    double minimumY = first.centerY() - first.height() / 2.0D;
    double maximumY = first.centerY() + first.height() / 2.0D;
    double minimumZ = first.centerZ() - first.depth() / 2.0D;
    double maximumZ = first.centerZ() + first.depth() / 2.0D;
    for (int index = 1; index < elements.size(); index++) {
      ParticleRect bounds = elementBounds(elements.get(index));
      minimumX = Math.min(minimumX, bounds.centerX() - bounds.width() / 2.0D);
      maximumX = Math.max(maximumX, bounds.centerX() + bounds.width() / 2.0D);
      minimumY = Math.min(minimumY, bounds.centerY() - bounds.height() / 2.0D);
      maximumY = Math.max(maximumY, bounds.centerY() + bounds.height() / 2.0D);
      minimumZ = Math.min(minimumZ, bounds.centerZ() - bounds.depth() / 2.0D);
      maximumZ = Math.max(maximumZ, bounds.centerZ() + bounds.depth() / 2.0D);
    }
    return new ParticleRect((minimumX + maximumX) / 2.0D, (minimumY + maximumY) / 2.0D,
        (minimumZ + maximumZ) / 2.0D, maximumX - minimumX, maximumY - minimumY,
        maximumZ - minimumZ);
  }

  private ParticleRect elementBounds(PreviewElement element) {
    double unit = pixel();
    double width;
    double height;
    if (element instanceof PreviewElement.Panel panel) {
      width = panel.width() * unit;
      height = panel.height() * unit;
    } else if (element instanceof PreviewElement.Cell cell) {
      width = cell.size() * unit;
      height = cell.size() * unit;
    } else if (element instanceof PreviewElement.Slot slot) {
      width = slot.size() * unit;
      height = slot.size() * unit;
    } else if (element instanceof PreviewElement.Label label) {
      ParticleRect text = ParticleTextLayout.textBounds(label.particleText().get().text(), baseTextScale());
      width = text.width();
      height = text.height();
    } else {
      width = unit;
      height = unit;
    }
    return new ParticleRect(element.x() * unit, element.y() * unit, element.z() * unit,
        width, height, unit);
  }

  public void refreshVisuals() {
    if (!open) {
      return;
    }
    close();
    open();
  }

  public void close() {
    open = false;
    visualsShown = false;
    try {
      displayGroup.batch(this::despawnVisuals);
      displayGroup.close();
    } catch (RuntimeException failure) {
      DisplayEntityManager.retire(Gloss.instance, displayGroup);
      throw failure;
    }
  }

  private void despawnVisuals() {
    for (Rendered r : rendered) {
      if (r.decoration != null) {
        r.decoration.remove();
      }
      despawn(r.background);
      despawn(r.item);
      despawn(r.count);
      r.background = null;
      r.item = null;
      r.count = null;
    }
    posePinned = false;
  }

  /**
   * True when anything {@link #at} reads has moved far enough since the layout was last placed to
   * be worth placing again.
   *
   * <p>Every element position is a pure function of the viewer's eye pose and the applied scale —
   * {@code recomputeAnchor} derives the anchor, the basis vectors and the facing from the eye
   * alone, and the target centre is fixed for the life of the preview. The deadbands are measured
   * against the pose the card was last placed at, not against the previous tick, so slow drift
   * still crosses them and is placed once rather than never. A pose that has moved is followed on
   * the tick it moves — the card is head-locked, so deferring it would trail the crosshair; the
   * saving is the whole reposition pass a still viewer never pays, and one flush for the elements
   * of a moving one. The applied scale stays an exact comparison: it only ever changes when
   * something already decided to rescale.
   */
  private boolean poseMoved() {
    if (posePinned && appliedScale == poseScale
        && withinTranslationDeadband()
        && Math.abs(yawDelta(eye.getYaw(), poseYaw)) < POSE_ROTATION_DEADBAND_DEGREES
        && Math.abs(eye.getPitch() - posePitch) < POSE_ROTATION_DEADBAND_DEGREES) {
      return false;
    }
    pinPose();
    return true;
  }

  private boolean withinTranslationDeadband() {
    double dx = eye.getX() - poseEyeX;
    double dy = eye.getY() - poseEyeY;
    double dz = eye.getZ() - poseEyeZ;
    return dx * dx + dy * dy + dz * dz < POSE_TRANSLATION_DEADBAND_SQUARED;
  }

  /** Signed shortest turn between two yaws, so 359.9 to 0.1 reads as a fifth of a degree. */
  private static float yawDelta(float yaw, float previous) {
    float delta = (yaw - previous) % 360F;
    if (delta > 180F) {
      return delta - 360F;
    }
    if (delta < -180F) {
      return delta + 360F;
    }
    return delta;
  }

  private void pinPose() {
    posePinned = true;
    poseEyeX = eye.getX();
    poseEyeY = eye.getY();
    poseEyeZ = eye.getZ();
    poseYaw = eye.getYaw();
    posePitch = eye.getPitch();
    poseScale = appliedScale;
  }

  /**
   * The viewer's personal scale, re-read only when someone actually adjusted one. The preview loop
   * asks for it twice a tick and the answer changes only on a scroll gesture.
   */
  private void refreshViewerScale() {
    int revision = PreviewScaleService.revision();
    if (revision == viewerScaleRevision) {
      return;
    }
    viewerScaleRevision = revision;
    viewerScale = PreviewScaleService.factor(player);
    viewerHidden = PreviewScaleService.isHidden(player);
  }

  private void seed(Rendered r) {
    switch (r.element) {
      case PreviewElement.Slot slot -> {
        ItemStack stack = slot.inventory().getItem(slot.slot());
        ItemStack initial = isEmpty(stack) ? null : stack.clone();
        r.appliedItem = initial;
        r.pendingItem = initial;
      }
      case PreviewElement.Cell cell -> {
        int color = cell.color().getAsInt();
        r.appliedColor = color;
        r.pendingColor = color;
      }
      case PreviewElement.Label label -> {
        Component text = safe(label.text().get());
        r.appliedText = text;
        r.pendingText = text;
      }
      case PreviewElement.Panel ignored -> {
      }
    }
  }

  private void spawn(Rendered r) {
    switch (r.element) {
      case PreviewElement.Panel panel -> {
        r.backgroundPx = new double[]{panel.x(), panel.y(), panel.z()};
        r.background = spawnBackground(r.backgroundPx, panel.width(), panel.height(), panel.color(), panel.style());
      }
      case PreviewElement.Cell cell -> {
        r.backgroundPx = new double[]{cell.x(), cell.y(), cell.z()};
        r.background = spawnBackground(r.backgroundPx, cell.size(), cell.size(), r.appliedColor, cell.style());
      }
      case PreviewElement.Slot slot -> {
        r.backgroundPx = new double[]{slot.x(), slot.y(), slot.z()};
        r.background = spawnBackground(r.backgroundPx, slot.size(), slot.size(), slot.wellColor(), slot.textStyle());
        if (r.appliedItem != null) {
          r.itemPx = new double[]{slot.x(), slot.y(), slot.z() + ITEM_Z_OFFSET};
          r.item = spawnItem(r.itemPx, r.appliedItem, slot.style());
          spawnCountIfNeeded(r, slot);
        }
      }
      case PreviewElement.Label label -> {
        r.backgroundPx = new double[]{label.x(), label.y(), label.z()};
        r.background = spawnText(r.backgroundPx, r.appliedText, label.backgroundColor(), label.style());
        updateDecoration(r, label);
      }
    }
  }

  /**
   * Collects rather than sends. Every element of a moving preview is teleported in the same tick to
   * the same single viewer, so the whole layout goes out as one batched send instead of up to three
   * send calls per element.
   */
  private void reposition(Rendered r, List<PacketWrapper<?>> teleports) {
    if (r.element instanceof PreviewElement.Label label) {
      updateDecoration(r, label);
    }
    if (r.background != null && r.backgroundPx != null) {
      collect(teleports, DisplayEntityManager.goToPacket(r.background, at(r.backgroundPx)));
    }
    if (r.item != null && r.itemPx != null) {
      collect(teleports, DisplayEntityManager.goToPacket(r.item, at(r.itemPx)));
    }
    if (r.count != null && r.countPx != null) {
      collect(teleports, DisplayEntityManager.goToPacket(r.count, at(r.countPx)));
    }
  }

  private static void collect(List<PacketWrapper<?>> teleports, PacketWrapper<?> teleport) {
    if (teleport == null) {
      return;
    }
    teleports.add(teleport);
  }

  private void applyDynamic(Rendered r) {
    switch (r.element) {
      case PreviewElement.Cell ignored -> {
        if (r.background != null && r.pendingColor != r.appliedColor) {
          r.appliedColor = r.pendingColor;
          DisplayEntityManager.changeTextBackground(r.background, r.appliedColor);
        }
      }
      case PreviewElement.Label label -> {
        Component pending = r.pendingText;
        if (r.background != null && pending != null && !pending.equals(r.appliedText)) {
          r.appliedText = pending;
          DisplayEntityManager.changeName(r.background, pending);
          updateDecoration(r, label);
        }
      }
      case PreviewElement.Slot slot -> applySlot(r, slot);
      case PreviewElement.Panel ignored -> {
      }
    }
  }

  private void applySlot(Rendered r, PreviewElement.Slot slot) {
    ItemStack pending = r.pendingItem;
    boolean pendingEmpty = isEmpty(pending);
    boolean appliedEmpty = r.appliedItem == null;
    if (pendingEmpty && appliedEmpty) {
      return;
    }
    if (pendingEmpty) {
      despawn(r.item);
      despawn(r.count);
      r.item = null;
      r.count = null;
      r.appliedItem = null;
      return;
    }
    if (!pending.equals(r.appliedItem)) {
      r.appliedItem = pending.clone();
      if (r.item == null) {
        r.itemPx = new double[]{slot.x(), slot.y(), slot.z() + ITEM_Z_OFFSET};
        r.item = spawnItem(r.itemPx, r.appliedItem, slot.style());
      } else {
        DisplayEntityManager.changeItem(r.item, r.appliedItem);
      }
      updateCount(r, slot, r.appliedItem.getAmount());
    }
  }

  /**
   * The in-flight guard is claimed with a compare-and-set: the tick thread arms it while a region
   * or entity thread is the one that clears it, so a plain write could drop a refresh by landing
   * between another thread's read and its reset.
   */
  private void scheduleRefresh(boolean checkAccess) {
    if (!refreshScheduled.compareAndSet(false, true)) {
      return;
    }
    GlossTelemetry.countPreviewRefresh();
    Runnable read = () -> {
      try {
        refreshVisibility();
        Layout pending = pendingLayout.get();
        List<Rendered> targets = pending == null ? rendered : pending.rendered();
        SlotSnapshot slots = SlotSnapshot.of(targets);
        for (Rendered r : targets) {
          readDynamic(r, slots);
        }
      } finally {
        refreshScheduled.set(false);
      }
    };
    ContainerPreviewAccess.ViewerAccess access = checkAccess
        ? ContainerPreviewAccess.capture(player)
        : null;
    if (block != null) {
      Runnable blockRead = () -> {
        if (checkAccess) {
          boolean canOpen = ContainerPreviewAccess.canOpen(player, block, access);
          if (canOpen != showsContents) {
            accessStateMatches = false;
            refreshScheduled.set(false);
            return;
          }
        }
        if (!showsContents) {
          if (document == null) {
            refreshScheduled.set(false);
          } else {
            read.run();
          }
          return;
        }
        if (block.getType() == Material.ENDER_CHEST) {
          if (!SchedulerUtils.runEntity(Gloss.instance, player, read)) {
            refreshScheduled.set(false);
          }
          return;
        }
        read.run();
      };
      if (!FoliaScheduler.runRegion(Gloss.instance, block.getLocation(), blockRead)) {
        if (FoliaScheduler.isFolia(Gloss.instance.getServer())) {
          refreshScheduled.set(false);
        } else {
          blockRead.run();
        }
      }
      return;
    }
    if (entity != null) {
      Runnable entityRead = () -> {
        if (checkAccess) {
          boolean canOpen = ContainerPreviewAccess.canOpen(player, entity, access);
          if (canOpen != showsContents) {
            accessStateMatches = false;
            refreshScheduled.set(false);
            return;
          }
        }
        if (showsContents || document != null) {
          read.run();
        } else {
          refreshScheduled.set(false);
        }
      };
      if (!SchedulerUtils.runEntity(Gloss.instance, entity, entityRead)) {
        refreshScheduled.set(false);
      }
      return;
    }
    read.run();
  }

  private void refreshVisibility() {
    if (document == null) {
      return;
    }
    CompiledPreviewDocument.Visibility current = document.visibility(context);
    if (current.equals(visibility)) {
      return;
    }
    pendingLayout.set(prepareLayout(document.build(context)));
    visibility = current;
  }

  private void applyPendingLayout() {
    Layout pending = pendingLayout.getAndSet(null);
    if (pending == null) {
      return;
    }
    despawnVisuals();
    elements = pending.elements();
    rendered = pending.rendered();
    visualsShown = false;
  }

  private record Layout(List<PreviewElement> elements, List<Rendered> rendered) {
  }

  private void readDynamic(Rendered r, SlotSnapshot slots) {
    switch (r.element) {
      case PreviewElement.Slot slot -> readSlot(r, slot, slots);
      case PreviewElement.Cell cell -> r.pendingColor = cell.color().getAsInt();
      case PreviewElement.Label label -> r.pendingText = safe(label.text().get());
      case PreviewElement.Panel ignored -> {
      }
    }
  }

  /**
   * The container read once for a whole refresh pass. Every slot a document emits comes from the
   * one inventory its context selected, and {@code getItem} builds a fresh stack mirror per call,
   * so the pass reads the contents array once instead of once per slot. A layout that somehow
   * mixes inventories keeps the per-slot read for the odd ones out.
   */
  private record SlotSnapshot(Inventory inventory, ItemStack[] contents) {

    private static SlotSnapshot of(List<Rendered> targets) {
      for (Rendered r : targets) {
        if (r.element instanceof PreviewElement.Slot slot) {
          return new SlotSnapshot(slot.inventory(), slot.inventory().getContents());
        }
      }
      return null;
    }

    private ItemStack item(PreviewElement.Slot slot) {
      int index = slot.slot();
      if (slot.inventory() != inventory || contents == null || index < 0 || index >= contents.length) {
        return slot.inventory().getItem(index);
      }
      return contents[index];
    }
  }

  /**
   * A refresh clones a slot only when its contents actually changed. The comparison is the one
   * {@code ItemStack.equals} makes — same amount, same everything else — so an unchanged slot keeps
   * publishing the stack it already published, and {@link #applySlot} still sees an equal value and
   * sends nothing. The previous pending stack is the reference rather than the applied one because
   * this runs on the target's region thread while the applied side belongs to the viewer's.
   */
  private void readSlot(Rendered r, PreviewElement.Slot slot, SlotSnapshot slots) {
    ItemStack stack = slots == null ? slot.inventory().getItem(slot.slot()) : slots.item(slot);
    if (isEmpty(stack)) {
      r.pendingItem = null;
      return;
    }
    ItemStack previous = r.pendingItem;
    if (previous != null && previous.getAmount() == stack.getAmount() && previous.isSimilar(stack)) {
      return;
    }
    r.pendingItem = stack.clone();
  }

  private UUID spawnBackground(double[] px, int width, int height, int color, IconDisplayStyle style) {
    float shrink = (float) depthShrink(px[2]);
    float scaleX = bgScaleX(width) * shrink * style.scaleX();
    float scaleY = bgScaleY(height) * shrink * style.scaleY();
    DisplayEntity displayEntity = DisplayEntity.Builder.textDisplay(
        Component.text(" "), at(px), scaleX, scaleY, style.scaleZ(), BILLBOARD_FIXED, TEXT_FLAGS, color, TEXT_OPACITY_HIDDEN);
    TextDisplayStyle.apply(displayEntity, style);
    displayEntity.textFlags((byte) (style.textFlags() & 0x03));
    displayEntity.textOpacity(TEXT_OPACITY_HIDDEN);
    displayEntity.backgroundColor(color);
    displayEntity.teleportDuration(TELEPORT_INTERPOLATION_TICKS);
    displayEntity.translation(backgroundCenteringTranslation(scaleX, scaleY));
    UUID uuid = DisplayEntityManager.add(displayGroup, displayEntity);
    DisplayEntityManager.spawn(uuid, player);
    return uuid;
  }

  private void rescale(Rendered r) {
    switch (r.element) {
      case PreviewElement.Panel panel -> retransformBackground(r.background, panel.width(), panel.height(), r.backgroundPx[2], panel.style());
      case PreviewElement.Cell cell -> retransformBackground(r.background, cell.size(), cell.size(), r.backgroundPx[2], cell.style());
      case PreviewElement.Slot slot -> {
        retransformBackground(r.background, slot.size(), slot.size(), r.backgroundPx[2], slot.textStyle());
        if (r.item != null) {
          float scale = itemScale() * (float) depthShrink(r.itemPx[2]);
          DisplayEntityManager.changeScale(r.item, scale * slot.style().scaleX(), scale * slot.style().scaleY(), scale * slot.style().scaleZ());
        }
        if (r.count != null) {
          float scale = baseTextScale() * (float) depthShrink(r.countPx[2]);
          DisplayEntityManager.changeTransform(r.count, scale * slot.textStyle().scaleX(), scale * slot.textStyle().scaleY(),
              slot.textStyle().scaleZ(), textCenteringTranslation(scale * slot.textStyle().scaleX(), scale * slot.textStyle().scaleY()));
        }
      }
      case PreviewElement.Label label -> {
        float scale = baseTextScale() * (float) depthShrink(r.backgroundPx[2]);
        DisplayEntityManager.changeTransform(r.background, scale * label.style().scaleX(), scale * label.style().scaleY(),
            label.style().scaleZ(), textCenteringTranslation(scale * label.style().scaleX(), scale * label.style().scaleY()));
        updateDecoration(r, label);
      }
    }
  }

  private void retransformBackground(UUID uuid, int widthPx, int heightPx, double z, IconDisplayStyle style) {
    float shrink = (float) depthShrink(z);
    float scaleX = bgScaleX(widthPx) * shrink * style.scaleX();
    float scaleY = bgScaleY(heightPx) * shrink * style.scaleY();
    DisplayEntityManager.changeTransform(uuid, scaleX, scaleY, style.scaleZ(), backgroundCenteringTranslation(scaleX, scaleY));
  }

  private Vector3f backgroundCenteringTranslation(float scaleX, float scaleY) {
    return new Vector3f(
        (float) (-BACKGROUND_CENTER_X_PX * scaleX * VANILLA_TEXT_BLOCKS_PER_PIXEL),
        (float) (-BACKGROUND_HALF_HEIGHT_PX * scaleY * VANILLA_TEXT_BLOCKS_PER_PIXEL),
        0F);
  }

  private Vector3f textCenteringTranslation(float scaleX, float scaleY) {
    return new Vector3f(
        (float) (-TEXT_CENTER_X_PX * scaleX * VANILLA_TEXT_BLOCKS_PER_PIXEL),
        (float) (-TEXT_HALF_HEIGHT_PX * scaleY * VANILLA_TEXT_BLOCKS_PER_PIXEL),
        0F);
  }

  private float bgScaleX(int widthPx) {
    return (float) (baseTextScale() * (widthPx / SPACE_BACKGROUND_WIDTH_PX));
  }

  private float bgScaleY(int heightPx) {
    return (float) (baseTextScale() * (heightPx / SPACE_BACKGROUND_HEIGHT_PX));
  }

  private float itemScale() {
    return (float) (ITEM_PX * pixel());
  }

  private UUID spawnText(double[] px, Component text, int backgroundColor, IconDisplayStyle style) {
    float scale = baseTextScale() * (float) depthShrink(px[2]);
    DisplayEntity displayEntity = DisplayEntity.Builder.textDisplay(
        text, at(px), scale * style.scaleX(), scale * style.scaleY(), style.scaleZ(),
        style.billboard().metadataValue(), style.textFlags(), backgroundColor, (byte) (style.textOpacity() & 0xFF));
    TextDisplayStyle.apply(displayEntity, style);
    displayEntity.backgroundColor(backgroundColor);
    displayEntity.teleportDuration(TELEPORT_INTERPOLATION_TICKS);
    displayEntity.translation(textCenteringTranslation(scale * style.scaleX(), scale * style.scaleY()));
    UUID uuid = DisplayEntityManager.add(displayGroup, displayEntity);
    DisplayEntityManager.spawn(uuid, player);
    return uuid;
  }

  private UUID spawnItem(double[] px, ItemStack stack, IconDisplayStyle style) {
    float scale = itemScale() * (float) depthShrink(px[2]);
    DisplayEntity displayEntity = DisplayEntity.Builder.itemDisplay(stack, at(px), scale, BILLBOARD_FIXED, ITEM_DISPLAY_CONTEXT);
    TextDisplayStyle.apply(displayEntity, style);
    displayEntity.teleportDuration(TELEPORT_INTERPOLATION_TICKS);
    displayEntity.scale(new Vector3f(scale * style.scaleX(), scale * style.scaleY(), scale * style.scaleZ()));
    UUID uuid = DisplayEntityManager.add(displayGroup, displayEntity);
    DisplayEntityManager.spawn(uuid, player);
    return uuid;
  }

  private void spawnCountIfNeeded(Rendered r, PreviewElement.Slot slot) {
    if (r.appliedItem == null || r.appliedItem.getAmount() <= 1) {
      return;
    }
    updateCount(r, slot, r.appliedItem.getAmount());
  }

  private void updateCount(Rendered r, PreviewElement.Slot slot, int amount) {
    if (amount <= 1) {
      despawn(r.count);
      r.count = null;
      return;
    }
    Component text = Component.text(amount).color(NamedTextColor.WHITE).decorate(TextDecoration.BOLD);
    if (r.count == null) {
      r.countPx = new double[]{slot.x() + slot.size() / 2.0 - 4.0, slot.y() - slot.size() / 2.0 + LABEL_LINE_PX / 2.0, slot.z() + COUNT_Z_OFFSET};
      float scale = baseTextScale() * (float) depthShrink(r.countPx[2]);
      DisplayEntity displayEntity = DisplayEntity.Builder.textDisplay(
          text, at(r.countPx), scale, scale, 1F, BILLBOARD_FIXED, TEXT_FLAGS, 0, TEXT_OPACITY_VISIBLE);
      IconDisplayStyle style = slot.textStyle();
      TextDisplayStyle.apply(displayEntity, style);
      displayEntity.teleportDuration(TELEPORT_INTERPOLATION_TICKS);
      displayEntity.scale(new Vector3f(scale * style.scaleX(), scale * style.scaleY(), style.scaleZ()));
      displayEntity.translation(textCenteringTranslation(scale * style.scaleX(), scale * style.scaleY()));
      r.count = DisplayEntityManager.add(displayGroup, displayEntity);
      DisplayEntityManager.spawn(r.count, player);
    } else {
      DisplayEntityManager.changeName(r.count, text);
    }
  }

  private void updateDecoration(Rendered rendered, PreviewElement.Label label) {
    if (!label.box().enabled() || rendered.background == null) {
      return;
    }
    if (rendered.decoration == null) {
      rendered.decoration = new PacketTextDecoration(player, displayGroup);
    }
    float scale = baseTextScale() * (float) depthShrink(rendered.backgroundPx[2]);
    IconDisplayStyle style = label.style();
    rendered.decoration.update(new PacketTextDecoration.Update(at(rendered.backgroundPx),
        LegacyComponentSerializer.legacySection().serialize(rendered.appliedText), style, label.box(),
        new HologramPresentation(scale, scale, 1D, 0D, 0D, 0D, 1D),
        textCenteringTranslation(scale * style.scaleX(), scale * style.scaleY()), 0));
  }

  private void despawn(UUID uuid) {
    if (uuid != null) {
      DisplayEntityManager.delete(uuid, player);
    }
  }

  private double pixel() {
    return appliedScale / LAYOUT_PIXELS_PER_BLOCK;
  }

  private float baseTextScale() {
    return (float) (pixel() / VANILLA_TEXT_BLOCKS_PER_PIXEL);
  }

  private Location at(double[] px) {
    return at(px[0], px[1], px[2]);
  }

  /**
   * Layout pixel to world position. Written out in components rather than through {@code Vector}
   * temporaries — the reposition pass runs this three times per element per tick — but the
   * arithmetic and its evaluation order are the ones the vector form produced, so the coordinates
   * are bit-identical.
   */
  private Location at(double pxX, double pxY, double pxZ) {
    double unit = pixel();
    double acrossX = pxX * unit;
    double acrossY = pxY * unit;
    double planeX = anchor.getX() + right.getX() * acrossX + up.getX() * acrossY;
    double planeY = anchor.getY() + right.getY() * acrossX + up.getY() * acrossY;
    double planeZ = anchor.getZ() + right.getZ() * acrossX + up.getZ() * acrossY;
    double shrink = depthShrink(pxZ);
    Location projected = eye.clone();
    projected.setX(eye.getX() + (planeX - eye.getX()) * shrink);
    projected.setY(eye.getY() + (planeY - eye.getY()) * shrink);
    projected.setZ(eye.getZ() + (planeZ - eye.getZ()) * shrink);
    projected.setYaw(planeYaw);
    projected.setPitch(planePitch);
    return projected;
  }

  private double depthShrink(double z) {
    return Math.max(MIN_DEPTH_SHRINK, 1.0 - z * DEPTH_FRACTION_PER_UNIT);
  }

  private void recomputeAnchor() {
    Location eye = player.getEyeLocation();
    Vector look = eye.getDirection();
    if (look.lengthSquared() <= 1.0E-6) {
      look = new Vector(0, 0, 1);
    }
    look.normalize();
    Vector worldUp = new Vector(0, 1, 0);
    Vector computedRight = look.clone().crossProduct(worldUp);
    if (computedRight.lengthSquared() <= 1.0E-6) {
      double yaw = Math.toRadians(eye.getYaw());
      computedRight = new Vector(Math.cos(yaw), 0, Math.sin(yaw));
    }
    computedRight.normalize();
    Vector computedUp = computedRight.clone().crossProduct(look);
    if (computedUp.lengthSquared() <= 1.0E-6) {
      computedUp = worldUp;
    }
    computedUp.normalize();

    double distanceToTarget = eye.toVector().distance(targetCenter);
    double surfaceDistance = Math.max(0.0, distanceToTarget - HALF_BLOCK);
    double anchorDistance = Math.max(MIN_DISTANCE, Math.min(COMFORT_DISTANCE, surfaceDistance - EDGE_MARGIN));
    double distanceFactor = Math.max(MIN_SCALE_FACTOR, Math.min(1.0, anchorDistance / COMFORT_DISTANCE));

    this.scaleTarget = documentScale * viewerScale * distanceFactor;
    this.right = computedRight;
    this.up = computedUp;
    this.eye = eye;
    this.anchorDistance = anchorDistance;
    this.planeYaw = eye.getYaw() - 180F;
    this.planePitch = -eye.getPitch();
    this.anchor = eye.clone().add(look.clone().multiply(anchorDistance));
    this.anchor.setYaw(0F);
    this.anchor.setPitch(0F);
  }

  private static Component safe(Component component) {
    return component == null ? Component.empty() : component;
  }

  private static boolean isEmpty(ItemStack stack) {
    return stack == null || stack.getType() == Material.AIR || stack.getAmount() < 1;
  }

  private static final class Rendered {
    private final PreviewElement element;
    private UUID background;
    private PacketTextDecoration decoration;
    private UUID item;
    private UUID count;
    private double[] backgroundPx;
    private double[] itemPx;
    private double[] countPx;
    private ItemStack appliedItem;
    private int appliedColor;
    private Component appliedText;
    private volatile ItemStack pendingItem;
    private volatile int pendingColor;
    private volatile Component pendingText;

    private Rendered(PreviewElement element) {
      this.element = element;
    }
  }

  @Override
  public boolean equals(Object o) {
    if (this == o) {
      return true;
    }
    if (!(o instanceof ContainerPreview other)) {
      return false;
    }
    return Objects.equals(block, other.block) && Objects.equals(entity, other.entity) && Objects.equals(player, other.player);
  }

  @Override
  public int hashCode() {
    return Objects.hash(player, block, entity);
  }
}
