package art.arcane.gloss.menu.icon;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.api.HologramPresentation;
import art.arcane.gloss.api.IconDisplayStyle;
import art.arcane.gloss.api.HologramBox;
import art.arcane.gloss.hologram.HologramBoxLayout;
import art.arcane.gloss.hologram.PacketTextDecoration;
import com.github.retrooper.packetevents.util.Vector3f;
import art.arcane.gloss.GlossConfig;
import art.arcane.gloss.config.icon.TextIconData;
import art.arcane.gloss.exceptions.MenuIconException;
import art.arcane.gloss.menu.DisplayEntityManager;
import art.arcane.gloss.menu.MenuSession;
import art.arcane.gloss.menu.MenuTransform;
import art.arcane.gloss.text.TextDisplayLayout;
import art.arcane.gloss.text.TextPipeline;
import art.arcane.gloss.particle.ParticleText;
import art.arcane.gloss.util.common.TextUtils;
import art.arcane.gloss.util.common.math.CollisionPlane;
import net.kyori.adventure.text.Component;
import net.kyori.adventure.text.serializer.legacy.LegacyComponentSerializer;
import org.bukkit.Location;
import org.bukkit.entity.Player;
import org.bukkit.util.Vector;

import art.arcane.gloss.expr.ExprScope;
import java.util.function.UnaryOperator;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;
import java.util.UUID;

public class TextMenuIcon extends MenuIcon<TextIconData> {

  private final List<Component> components;
  private final ExprScope expressionScope;
  private PacketTextDecoration decoration;
  private int refreshInterval;
  /**
   * The post-pipeline string each line was last parsed from. MiniMessage parsing is deterministic,
   * so an unchanged string re-parses to an equal Component — comparing the strings first lets a
   * refresh whose placeholders did not move skip the parse entirely.
   */
  private List<String> parsedFrom;
  private String sourceText;
  private boolean dynamicSource;
  private boolean refreshFailureLogged;
  private int refreshCountdown;
  /**
   * What the box was last measured and sent from. {@code applyOrientation} runs every tick from the
   * hover pass, and the decoration update it builds costs a legacy serialise per line, a box
   * measure and two Location clones — all of it thrown away by the equality check downstream when
   * nothing moved. These are the update's inputs, compared before any of that work happens.
   */
  private String decorationText;
  private MenuTransform decorationTransform;
  private double decorationX;
  private double decorationY;
  private double decorationZ;
  private int measuredPixels = -1;

  public TextMenuIcon(MenuSession session, Location loc, TextIconData data, ExprScope expressionScope) throws MenuIconException {
    super(session, loc, data);
    this.expressionScope = expressionScope;
    sourceText = data.text();
    dynamicSource = TextPipeline.viewerDependent(sourceText);
    parsedFrom = new ArrayList<>();
    components = new ArrayList<>();
    components.addAll(render(sourceText));
    refreshInterval = refreshInterval(data, sourceText, GlossConfig.current().text().functions());
    refreshCountdown = refreshInterval;
  }

  @Override
  protected List<UUID> createDisplayEntities(Location loc) {
    List<UUID> uuids = new ArrayList<>(components.size());
    Location lineLocation = transform().localPosition(
        loc,
        new Vector(0F, ((components.size() - 1) / 2F * localLineHeight()) - localLineHeight(), 0F)
    );
    components.forEach(c -> {
      uuids.add(DisplayEntityManager.add(session.displayGroup(), textDisplay(c, lineLocation)));
      lineLocation.add(transform().localVector(new Vector(0F, -localLineHeight(), 0F)));
    });
    return uuids;
  }

  @Override
  public void spawn() {
    super.spawn();
    updateDecoration();
  }

  @Override
  public void remove() {
    if (decoration != null) {
      decoration.remove();
    }
    decorationText = null;
    decorationTransform = null;
    super.remove();
  }

  @Override
  public void move(Vector offset) {
    super.move(offset);
    updateDecoration();
  }

  @Override
  protected void applyOrientation() {
    super.applyOrientation();
    updateDecoration();
  }

  private void updateDecoration() {
    if (!data.box().enabled() || displayEntities == null || components == null) {
      return;
    }
    if (decoration == null) {
      decoration = new PacketTextDecoration(session.getPlayer());
    }
    List<String> lines = new ArrayList<>(components.size());
    for (Component component : components) {
      lines.add(LegacyComponentSerializer.legacySection().serialize(component));
    }
    String text = String.join("\n", lines);
    MenuTransform transform = transform();
    Vector center = textBoundingBoxCenter(position);
    if (transform == decorationTransform && text.equals(decorationText)
        && center.getX() == decorationX && center.getY() == decorationY && center.getZ() == decorationZ) {
      return;
    }
    decorationTransform = transform;
    decorationText = text;
    decorationX = center.getX();
    decorationY = center.getY();
    decorationZ = center.getZ();
    HologramBoxLayout layout = HologramBoxLayout.measure(text, style.lineWidth(), data.box());
    Location anchor = transform.orient(position);
    anchor.setX(center.getX());
    anchor.setY(center.getY());
    anchor.setZ(center.getZ());
    float scale = uiScale();
    float offsetY = -layout.textHeight() / 2F * 0.025F * scale * style.scaleY();
    decoration.update(new PacketTextDecoration.Update(anchor, text, style, data.box(),
        new HologramPresentation(scale, scale, scale, 0D, 0D, transform.displayRoll(), 1D),
        decorationTranslation(offsetY, transform.displayRoll()), motionTicks()));
  }

  static Vector3f decorationTranslation(float offsetY, float displayRoll) {
    double roll = Math.toRadians(displayRoll);
    return new Vector3f((float) (-Math.sin(roll) * offsetY), (float) (Math.cos(roll) * offsetY), 0F);
  }

  @Override
  public double frameMargin() {
    return boxMargin(data.box(), uiScale() * style.scaleY());
  }

  public static double boxMargin(HologramBox box, float scale) {
    return box.enabled() ? (box.padding() + box.borderWidth()) * 0.025F * scale : 0D;
  }

  @Override
  public CollisionPlane createBoundingBox(Location anchor) {
    if (measuredPixels < 0) {
      measuredPixels = measurePixels(components, style.lineWidth(), data.box());
    }
    float width = measuredPixels * TextDisplayLayout.PIXEL_SIZE * uiScale() * style.scaleX();
    return transform().createPlane(textBoundingBoxCenter(anchor), width, components.size() * scaledLineHeight());
  }

  static int measurePixels(List<Component> lines, int lineWidth, HologramBox box) {
    int widest = 0;
    for (Component line : lines) {
      String legacy = LegacyComponentSerializer.legacySection().serialize(line);
      widest = Math.max(widest, HologramBoxLayout.measure(legacy, lineWidth, box).textWidth());
    }
    return widest;
  }

  @Override
  public void tick() {
    if (refreshInterval == 0 || !dynamicSource) {
      return;
    }
    refreshCountdown--;
    if (refreshCountdown > 0) {
      return;
    }
    refreshCountdown = refreshInterval;
    try {
      updateText(sourceText);
      refreshFailureLogged = false;
    } catch (RuntimeException failure) {
      if (!refreshFailureLogged) {
        refreshFailureLogged = true;
        Gloss.logExceptionStack(false, failure,
            "Failed to refresh text placeholders in menu %s for %s; retaining the previous text.",
            session.getId(), session.getPlayer().getName());
      }
    }
  }

  public void updateName(int index, Component c) {
    if (index >= components.size())
      return;
    components.set(index, c);
    measuredPixels = -1;
    DisplayEntityManager.changeName(this.displayEntities.get(index), c);
  }

  @Override
  public ParticleText.Rendered particleText() {
    return ParticleText.renderLegacy(sourceText, this::renderScopedText);
  }

  public boolean matchesAppearance(IconDisplayStyle nextStyle, HologramBox nextBox, Integer refreshTicks) {
    return style.equals(IconDisplayStyle.resolve(nextStyle))
        && data.box().equals(nextBox == null ? HologramBox.defaults() : nextBox)
        && Objects.equals(data.refreshTicks(), refreshTicks);
  }

  public boolean updateText(String text) {
    sourceText = text;
    dynamicSource = TextPipeline.viewerDependent(sourceText);
    refreshInterval = refreshInterval(data, sourceText, GlossConfig.current().text().functions());
    refreshCountdown = refreshInterval;
    if (displayEntities == null || displayEntities.size() != components.size())
      return false;

    List<Component> replacement = render(text);
    if (replacement.equals(components)) {
      return true;
    }

    if (replacement.size() != components.size()) {
      remove();
      components.clear();
      components.addAll(replacement);
      measuredPixels = -1;
      spawn();
      markGeometryChanged();
      return true;
    }

    for (int index = 0; index < replacement.size(); index++) {
      if (replacement.get(index).equals(components.get(index)))
        continue;
      updateName(index, replacement.get(index));
    }

    updateDecoration();
    markGeometryChanged();
    return true;
  }

  static int refreshInterval(TextIconData data, String text, boolean functionsEnabled) {
    if (data.refreshTicks() != null) {
      return data.refreshTicks();
    }
    return functionsEnabled && TextPipeline.requiresFastRefresh(text) ? 1 : TextIconData.DEFAULT_REFRESH_TICKS;
  }

  /**
   * Renders one component per line, reusing the previous line's component whenever the text that
   * produced it is unchanged. Updates the parse cache as a side effect.
   */
  private String renderScopedText(String text) {
    Gloss plugin = Gloss.instance;
    return plugin == null || plugin.runtime().text() == null ? text
        : plugin.runtime().text().renderScoped(session.getPlayer(), text, expressionScope, UnaryOperator.identity());
  }

  private List<Component> render(String text) {
    String[] lines = (text == null ? "" : text).split("\n");
    List<Component> rendered = new ArrayList<>(lines.length);
    List<String> sources = new ArrayList<>(lines.length);
    int cached = Math.min(parsedFrom.size(), components.size());
    for (int index = 0; index < lines.length; index++) {
      String piped = ParticleText.render(lines[index], this::renderScopedText).text();
      sources.add(piped);
      if (index < cached && piped.equals(parsedFrom.get(index))) {
        rendered.add(components.get(index));
      } else {
        rendered.add(TextUtils.parse(piped));
      }
    }
    parsedFrom = sources;
    return rendered;
  }

}
