package art.arcane.gloss.menu;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.service.VisibilityGovernor;
import art.arcane.gloss.api.HoloClickTrigger;
import art.arcane.gloss.GlossConfig;
import art.arcane.gloss.api.internal.ApiMenuHandle;
import art.arcane.gloss.config.MenuComponentData;
import art.arcane.gloss.expr.ExprScope;
import art.arcane.gloss.config.MenuDefinitionData;
import art.arcane.gloss.condition.ShowCondition;
import art.arcane.gloss.menu.action.ActionContext;
import art.arcane.gloss.menu.action.SessionActionContext;
import art.arcane.gloss.menu.components.ClickableComponent;
import art.arcane.gloss.menu.components.MenuComponent;
import art.arcane.gloss.particle.ParticleFrame;
import art.arcane.gloss.api.ParticleLayer;
import art.arcane.gloss.particle.ParticleRect;
import art.arcane.gloss.particle.ParticleText;
import art.arcane.gloss.particle.ParticleTextLayout;
import art.arcane.gloss.util.common.math.CollisionPlane;
import org.bukkit.Location;
import org.bukkit.entity.Player;
import org.bukkit.util.Vector;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.logging.Level;

public class MenuSession {

  private final String id;
  private final Player player;
  private final boolean freezePlayer, followPlayer;
  private final boolean closeOnDeath, closeOnTeleport;
  private final double maxDistance;
  private final double offsetDistance;
  private List<MenuComponent<?>> components = List.of();
  private final MenuDefinitionData definition;
  private final List<MenuDefinitionData.Variant> variants;
  private MenuDefinitionData.Variant selectedVariant;
  private List<ParticleLayer> particleLayers;
  private boolean readsEyePose;
  private final ShowCondition show;

  private Map<String, MenuComponent<?>> componentsById;
  private Map<String, ExprScope> componentScopes = Map.of();
  private SessionScope componentRootScope;

  private final ApiMenuHandle apiHandle;
  private final MenuSessionOptions options;
  private final SessionVariables variables;

  private MenuTransform transform;
  private float scaleMultiplier;
  private ShowCondition parentShow = ShowCondition.ALWAYS;
  private boolean active;

  /**
   * Identifies the tick pass currently running, and zero between passes. Every {@code show} in the
   * session — the menu's own and each component's — is evaluated at most once per pass, so the
   * visibility sweep, the components it opens and the geometry that follows all read one answer
   * instead of re-running the condition (and, through {@code papi(..)}, a whole placeholder
   * expansion) per component per tick. Outside a pass the conditions are live, so a click or a
   * freeze check still sees the state as it is now.
   */
  private final DisplayEntityGroup displayGroup;
  private VisibilityGovernor.Tier detailTier = VisibilityGovernor.Tier.FULL;
  private long conditionEpoch;
  private long conditionSequence;
  private long showEpoch;
  private boolean showMemo;

  public MenuSession(MenuDefinitionData data, Player p, MenuSessionOptions options) {
    this.id = data.getId();
    this.player = p;
    this.displayGroup = DisplayEntityManager.group(p, VisibilityGovernor.Surface.MENU);
    this.options = Objects.requireNonNull(options, "options");
    this.apiHandle = options.apiHandle();
    this.scaleMultiplier = options.scaleMultiplier();
    this.freezePlayer = data.isLockPosition();
    this.followPlayer = data.isFollowPlayer();
    this.maxDistance = data.getMaxDistance();
    this.closeOnDeath = data.isCloseOnDeath();
    this.closeOnTeleport = data.isCloseOnTeleport();
    this.offsetDistance = data.getOffset().lengthSquared();
    this.show = data.getShow();

    this.transform = options.transform();
    this.variables = SessionVariables.of(SessionVariables.evaluateDeclarations(data.getVars()), options.args());
    this.definition = data;
    this.variants = data.getVariants();
    this.selectedVariant = selectVariant();
    rebuildComponents(selectedVariant == null ? data.getComponents() : selectedVariant.components(),
        selectedVariant == null || selectedVariant.particleLayers() == null
            ? data.getParticleLayers() : selectedVariant.particleLayers());
  }

  private void rebuildComponents(List<MenuComponentData> declaredComponents, List<ParticleLayer> layers) {
    this.componentRootScope = new SessionScope(player, variables);
    List<ExpandedMenuComponent> declared = MenuComponentExpansion.expand(declaredComponents, componentRootScope);
    Map<String, MenuComponent<?>> uniqueComponents = new LinkedHashMap<>(declared.size());
    Map<String, ExprScope> scopes = new LinkedHashMap<>(declared.size());
    for (ExpandedMenuComponent expanded : declared) {
      scopes.putIfAbsent(expanded.data().id(), expanded.scope());
    }
    this.componentScopes = Map.copyOf(scopes);
    for (ExpandedMenuComponent expanded : declared) {
      MenuComponent<?> component = expanded.data().createComponent(this);
      if (component == null) {
        continue;
      }
      if (uniqueComponents.putIfAbsent(component.getId(), component) != null) {
        Gloss.log(Level.WARNING, "Menu \"%s\" declares duplicate component id \"%s\"; keeping the first component.",
            id, component.getId());
      }
    }
    closeComponents();
    this.components = List.copyOf(new ArrayList<>(uniqueComponents.values()));
    this.particleLayers = layers;
    this.componentsById = uniqueComponents;
    boolean eyeReader = false;
    for (MenuComponent<?> component : this.components) {
      if (component instanceof ClickableComponent<?>) {
        eyeReader = true;
        break;
      }
    }
    this.readsEyePose = eyeReader;
  }

  private MenuDefinitionData.Variant selectVariant() {
    if (variants.isEmpty()) {
      return null;
    }
    SessionScope scope = new SessionScope(player, variables);
    for (MenuDefinitionData.Variant variant : variants) {
      if (variant.when().matches(scope)) {
        return variant;
      }
    }
    return null;
  }

  private void refreshVariant() {
    MenuDefinitionData.Variant next = selectVariant();
    if (next == selectedVariant) {
      return;
    }
    rebuildComponents(next == null ? definition.getComponents() : next.components(),
        next == null || next.particleLayers() == null ? definition.getParticleLayers() : next.particleLayers());
    selectedVariant = next;
  }

  public ExprScope componentScope(String componentId) {
    ExprScope scope = componentScopes.get(componentId);
    return scope == null ? new SessionScope(player, variables) : scope;
  }

  public DisplayEntityGroup displayGroup() {
    return displayGroup;
  }

  public void setVisibilitySurface(VisibilityGovernor.Surface surface) {
    displayGroup.surface(surface);
  }

  public boolean isRendered() {
    return displayGroup.visible();
  }

  public String getId() {
    return id;
  }

  public Player getPlayer() {
    return player;
  }

  public boolean isFreezePlayer() {
    return freezePlayer && isShown();
  }

  public boolean isShown() {
    return active && conditionsMatch();
  }

  public boolean isActive() {
    return active;
  }

  /** The pass component memos key off, or zero when no pass is running; see {@link #conditionEpoch}. */
  public long conditionEpoch() {
    return conditionEpoch;
  }

  public void setParentShow(ShowCondition show) {
    parentShow = Objects.requireNonNull(show, "show");
  }

  private boolean conditionsMatch() {
    long epoch = conditionEpoch;
    if (epoch != 0L && showEpoch == epoch) {
      return showMemo;
    }
    boolean matches = show.matches(Gloss.instance, player) && parentShow.matches(Gloss.instance, player);
    if (epoch != 0L) {
      showMemo = matches;
      showEpoch = epoch;
    }
    return matches;
  }

  public boolean isFollowPlayer() {
    return followPlayer;
  }

  public boolean isCloseOnDeath() {
    return closeOnDeath;
  }

  public boolean isCloseOnTeleport() {
    return closeOnTeleport;
  }

  public double getMaxDistance() {
    return maxDistance;
  }

  public double getOffsetDistance() {
    return offsetDistance;
  }

  public List<MenuComponent<?>> getComponents() {
    return components;
  }

  public ApiMenuHandle getApiHandle() {
    return apiHandle;
  }

  public MenuSessionOptions getOptions() {
    return options;
  }

  /** This open's session variables: the document's {@code vars}, its arguments, and later writes. */
  public SessionVariables variables() {
    return variables;
  }

  /** The arguments this menu was opened with; they never change for the life of the session. */
  public Map<String, Object> args() {
    return variables.args();
  }

  public MenuTransform getTransform() {
    return transform;
  }

  public float getScaleMultiplier() {
    return scaleMultiplier;
  }

  public void drainApiUpdates() {
    ApiMenuHandle handle = apiHandle;
    if (handle == null || !handle.dirty()) {
      return;
    }

    handle.drain((componentId, icon) -> {
      MenuComponent<?> component = componentsById.get(componentId);
      if (component == null) {
        return;
      }

      try {
        component.applyIcon(icon);
      } catch (Exception ex) {
        Gloss.logExceptionStack(false, ex, "Failed to apply an API icon update to component %s of menu %s for %s.",
            componentId, id, player.getName());
      }
    });
  }

  public void move(Location loc) {
    this.transform = transform.withAnchor(loc);
    components.forEach(MenuComponent::applyTransform);
  }

  public void follow(Location loc) {
    this.transform = transform.withAnchorAndFacing(loc, loc.getYaw());
    components.forEach(MenuComponent::applyTransform);
  }

  public void refreshScale() {
    this.transform = transform.withScale(scaleMultiplier * GlossConfig.current().menus().uiScale());
    components.forEach(MenuComponent::applyTransform);
  }

  public void applyTransform(MenuTransform nextTransform, float nextScaleMultiplier) {
    if (!Float.isFinite(nextScaleMultiplier) || nextScaleMultiplier <= 0F) {
      throw new IllegalArgumentException("nextScaleMultiplier must be finite and greater than zero");
    }
    this.transform = Objects.requireNonNull(nextTransform, "nextTransform");
    this.scaleMultiplier = nextScaleMultiplier;
    components.forEach(MenuComponent::applyTransform);
  }

  /**
   * Drives every component from one eye pose. The pose is read once per session instead of once per
   * component — and not at all when nothing in the session reads it.
   */
  public void tick() {
    if (!active) {
      return;
    }
    conditionEpoch = ++conditionSequence;
    componentRootScope.refresh();
    displayGroup.begin();
    try {
      tickPass();
    } finally {
      conditionEpoch = 0L;
      displayGroup.end();
    }
  }

  private void tickPass() {
    updateDetailTier();
    refreshVariant();
    drainApiUpdates();
    boolean shown = isShown();
    for (MenuComponent<?> component : components) {
      component.refreshVisibility(shown);
    }
    if (!shown) {
      return;
    }
    Vector eyeOrigin = null;
    Vector eyeDirection = null;
    if (readsEyePose) {
      Location eye = player.getEyeLocation();
      eyeOrigin = eye.toVector();
      eyeDirection = eye.getDirection();
    }
    for (MenuComponent<?> component : components) {
      component.tick(eyeOrigin, eyeDirection);
    }
    emitParticleLayers();
  }

  public void open() {
    displayGroup.batch(this::openComponents);
  }

  private void openComponents() {
    updateDetailTier();
    refreshVariant();
    active = true;
    if (options.faceViewerOnOpen()) {
      this.transform = transform.withAnchorAndFacing(transform.anchor(), player.getEyeLocation().getYaw());
    }
    boolean shown = isShown();
    for (MenuComponent<?> component : components) {
      component.refreshVisibility(shown);
    }
  }

  public ActionContext actionContext(String componentId, HoloClickTrigger trigger) {
    return new SessionActionContext(this, componentId, options.navigator(), trigger);
  }

  public void close() {
    active = false;
    try {
      displayGroup.batch(this::closeComponents);
      displayGroup.close();
    } catch (RuntimeException failure) {
      DisplayEntityManager.retire(Gloss.instance, displayGroup);
      throw failure;
    }
  }

  private void closeComponents() {
    for (MenuComponent<?> component : components) {
      try {
        component.close();
      } catch (Exception ex) {
        Gloss.logExceptionStack(false, ex, "Failed to close menu component %s for %s.", component.getId(), player.getName());
      }
    }
  }

  public Location getCenterPoint() {
    return transform.menuOrigin();
  }

  public boolean isValid(Location loc) {
    Location centerPoint = getCenterPoint();
    return centerPoint.getWorld() != null
        && Objects.equals(loc.getWorld(), centerPoint.getWorld())
        && centerPoint.distanceSquared(loc) <= maxDistance * maxDistance + offsetDistance;
  }

  private void updateDetailTier() {
    VisibilityGovernor governor = Gloss.instance == null ? null : Gloss.instance.runtime().governor();
    if (governor == null) {
      detailTier = VisibilityGovernor.Tier.FULL;
      return;
    }
    Location anchor = transform.anchor();
    Location location = player.getLocation();
    detailTier = location.getWorld() != anchor.getWorld() ? VisibilityGovernor.Tier.CULLED
        : governor.tier(player, displayGroup.surface(), location.distanceSquared(anchor));
    displayGroup.culled(detailTier == VisibilityGovernor.Tier.CULLED);
  }

  private void emitParticleLayers() {
    if (detailTier != VisibilityGovernor.Tier.FULL || !displayGroup.visible() || particleLayers.isEmpty() || !Gloss.instance.runtime().cfg().particles().enabled()) {
      return;
    }
    long tick = System.currentTimeMillis() / 50L;
    for (ParticleLayer layer : particleLayers) {
      emitParticleLayer(layer, tick);
    }
  }

  private void emitParticleLayer(ParticleLayer layer, long tick) {
    String scope = layer.target().scope();
    if (scope.equals("projection")) {
      if (!Gloss.instance.runtime().particles().isDue(player, this, layer, tick)) {
        return;
      }
      ProjectionGeometry projection = projectionGeometry();
      if (projection != null) {
        Gloss.instance.runtime().particles().emit(player, this, projection.frame(), layer,
            List.of(projection.bounds()), tick);
      }
      return;
    }
    if (scope.equals("local")) {
      if (!Gloss.instance.runtime().particles().isDue(player, this, layer, tick)) {
        return;
      }
      CollisionPlane plane = transform.createPlane(transform.menuOrigin().toVector(), 0.0F, 0.0F);
      Gloss.instance.runtime().particles().emit(player, this, frame(plane), layer, List.of(), tick);
      return;
    }
    for (MenuComponent<?> component : components) {
      if (layer.target().component() != null
          && !layer.target().component().equals(component.getId().toLowerCase(Locale.ROOT))) {
        continue;
      }
      if (!Gloss.instance.runtime().particles().isDue(player, component, layer, tick)) {
        continue;
      }
      CollisionPlane plane = component.particlePlane();
      if (plane == null) {
        continue;
      }
      List<ParticleRect> targets = componentTargets(component, plane, layer);
      if (!targets.isEmpty()) {
        Gloss.instance.runtime().particles().emit(player, component, frame(plane), layer, targets, tick);
      }
    }
  }

  private List<ParticleRect> componentTargets(MenuComponent<?> component, CollisionPlane plane,
                                               ParticleLayer layer) {
    String scope = layer.target().scope();
    if (scope.equals("component")) {
      return List.of(ParticleRect.plane(plane.getWidth(), plane.getHeight()));
    }
    ParticleText.Rendered rendered = component.particleText();
    if (rendered == null) {
      return List.of();
    }
    if (scope.equals("text")) {
      return List.of(ParticleTextLayout.textBounds(rendered.text(), transform.scale()));
    }
    if (scope.equals("line")) {
      List<ParticleRect> lines = ParticleTextLayout.lineBounds(rendered.text(), transform.scale());
      int index = layer.target().line() - 1;
      return index < lines.size() ? List.of(lines.get(index)) : List.of();
    }
    if (scope.equals("span")) {
      boolean perLetter = layer.geometry().type().equals("letterBounds")
          || layer.geometry().type().equals("glyphOutline")
          || layer.geometry().type().equals("glyphFill");
      return ParticleTextLayout.bounds(rendered, layer.target().name(), transform.scale(), perLetter);
    }
    return List.of();
  }

  private ProjectionGeometry projectionGeometry() {
    CollisionPlane basis = null;
    List<CollisionPlane> planes = new ArrayList<>();
    for (MenuComponent<?> component : components) {
      CollisionPlane plane = component.particlePlane();
      if (plane != null) {
        planes.add(plane);
        if (basis == null) {
          basis = plane;
        }
      }
    }
    if (basis == null) {
      return null;
    }
    double minimumX = Double.POSITIVE_INFINITY;
    double minimumY = Double.POSITIVE_INFINITY;
    double minimumZ = Double.POSITIVE_INFINITY;
    double maximumX = Double.NEGATIVE_INFINITY;
    double maximumY = Double.NEGATIVE_INFINITY;
    double maximumZ = Double.NEGATIVE_INFINITY;
    Vector origin = basis.getCenter();
    Vector right = basis.getRight().clone().normalize();
    Vector up = basis.getUp().clone().normalize();
    Vector back = basis.getNormal().clone().normalize().multiply(-1.0D);
    for (CollisionPlane plane : planes) {
      Vector relative = plane.getCenter().clone().subtract(origin);
      double centerX = relative.dot(right);
      double centerY = relative.dot(up);
      double centerZ = relative.dot(back);
      minimumX = Math.min(minimumX, centerX - plane.getWidth() / 2.0D);
      maximumX = Math.max(maximumX, centerX + plane.getWidth() / 2.0D);
      minimumY = Math.min(minimumY, centerY - plane.getHeight() / 2.0D);
      maximumY = Math.max(maximumY, centerY + plane.getHeight() / 2.0D);
      minimumZ = Math.min(minimumZ, centerZ);
      maximumZ = Math.max(maximumZ, centerZ);
    }
    ParticleRect bounds = new ParticleRect(
        (minimumX + maximumX) / 2.0D,
        (minimumY + maximumY) / 2.0D,
        (minimumZ + maximumZ) / 2.0D,
        maximumX - minimumX,
        maximumY - minimumY,
        maximumZ - minimumZ);
    return new ProjectionGeometry(new ParticleFrame(origin.toLocation(transform.anchor().getWorld()), right, up, back), bounds);
  }

  private ParticleFrame frame(CollisionPlane plane) {
    Vector back = plane.getNormal().clone().normalize().multiply(-1.0D);
    return new ParticleFrame(plane.getCenter().toLocation(transform.anchor().getWorld()),
        plane.getRight(), plane.getUp(), back);
  }

  private record ProjectionGeometry(ParticleFrame frame, ParticleRect bounds) {
  }
}
