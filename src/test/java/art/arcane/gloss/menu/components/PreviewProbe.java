package art.arcane.gloss.menu.components;

import art.arcane.gloss.Gloss;
import art.arcane.gloss.GlossConfig;
import art.arcane.gloss.api.HoloClickTrigger;
import art.arcane.gloss.api.HologramBox;
import art.arcane.gloss.config.MenuComponentData;
import art.arcane.gloss.config.MenuDefinitionData;
import art.arcane.gloss.config.components.HitboxData;
import art.arcane.gloss.config.components.HoverEasing;
import art.arcane.gloss.config.components.SliderComponentData;
import art.arcane.gloss.doc.DocumentParsers;
import art.arcane.gloss.editor.PreviewScope;
import art.arcane.gloss.editor.PreviewVectors;
import art.arcane.gloss.menu.CharacterizationSupport;
import art.arcane.gloss.menu.ExpandedMenuComponent;
import art.arcane.gloss.menu.MenuTransform;
import art.arcane.gloss.menu.SessionVariables;
import art.arcane.gloss.menu.icon.TextMenuIcon;
import art.arcane.gloss.text.TextPipeline;
import art.arcane.gloss.util.common.math.CollisionPlane;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import org.bukkit.Location;
import org.bukkit.util.Vector;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;

/** What the parts of the plugin's menus do while they are looked at and pressed, for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(hover(), hitbox(), tooltip(), list(), slider(), toggle());
  }

  private static PreviewVectors hover() {
    PreviewVectors vectors = PreviewVectors.topic("menu-hover");
    for (int duration : new int[]{0, 1, 4}) {
      for (HoverEasing easing : HoverEasing.values()) {
        double progress = 0;
        List<Object> steps = new ArrayList<>();
        for (int tick = 0; tick < 12; tick++) {
          boolean selected = tick < 3 || tick > 5 && tick < 11;
          progress = ClickableComponent.nextHoverProgress(selected, progress, duration);
          steps.add(new Hovered(selected, progress, ClickableComponent.hoverDistance(0.35F, 1.5F, progress, easing)));
        }
        vectors.add("durationTicks", duration, "easing", easing.name().toLowerCase(java.util.Locale.ROOT), "highlight", 0.35,
          "uiScale", 1.5, "steps", steps);
      }
    }
    return vectors;
  }

  private record Hovered(boolean selected, double progress, double distance) {
  }

  private static MenuTransform transform(float pitch) {
    return new MenuTransform(new Location(null, 10D, 64D, 5D), new Vector(0D, 1D, 3D), 35F, pitch, 0F, 1.5F);
  }

  private static PreviewVectors hitbox() {
    PreviewVectors vectors = PreviewVectors.topic("menu-hitbox");
    Vector button = new Vector(9D, 65D, 7D);
    for (String hitbox : List.of("{\"width\":1,\"height\":1}", "{\"width\":1,\"height\":1,\"offset\":[0.5,0.25,-0.1]}",
      "{\"width\":1,\"height\":1,\"anchor\":\"menu\",\"offset\":[0.5,0.25,-0.1]}", "{\"width\":1,\"height\":1,\"anchor\":\"menu\"}")) {
      vectors.add("anchor", new Vector(10D, 64D, 5D), "offset", new Vector(0D, 1D, 3D), "yaw", 35, "pitch", 10, "scale", 1.5,
        "button", button, "hitbox", JsonParser.parseString(hitbox), "center", ClickableComponent.hitboxCenter(
          DocumentParsers.parseJson("hitbox", hitbox, HitboxData.class), transform(10F), button));
    }
    return vectors;
  }

  private static PreviewVectors tooltip() {
    PreviewVectors vectors = PreviewVectors.topic("menu-tooltip");
    Vector button = new Vector(9D, 65D, 7D);
    String[] boxes = {"{\"enabled\":false}", "{\"enabled\":true}", "{\"enabled\":true,\"padding\":7,\"borderWidth\":2}"};
    for (float pitch : new float[]{0F, 25F}) {
      MenuTransform transform = transform(pitch);
      CollisionPlane icon = transform.createPlane(button, 1F, 0.8F);
      CollisionPlane pane = transform.createPlane(transform.localPosition(new Location(null, 9D, 65D, 7D),
        TooltipPane.forward()).toVector(), 2F, 0.6F);
      for (int index = 0; index < boxes.length; index++) {
        String iconBox = boxes[index];
        String paneBox = boxes[(index + 1) % boxes.length];
        double gap = TooltipPane.gap(transform.scale(), margin(iconBox, transform), margin(paneBox, transform));
        vectors.add("yaw", 35, "pitch", pitch, "scale", transform.scale(), "button", button, "iconHeight", 0.8, "paneHeight", 0.6,
          "iconBox", JsonParser.parseString(iconBox), "paneBox", JsonParser.parseString(paneBox), "gap", gap, "pane", pane.getCenter(),
          "move", TooltipPane.aboveIcon(icon, pane, gap));
      }
    }
    return vectors;
  }

  private static double margin(String box, MenuTransform transform) {
    return TextMenuIcon.boxMargin(DocumentParsers.parseJson("box", box, HologramBox.class), transform.scale());
  }

  private static PreviewVectors list() {
    PreviewVectors vectors = PreviewVectors.topic("menu-list");
    String template = "\"template\":{\"type\":\"decoration\",\"icon\":{\"type\":\"text\",\"text\":\"{{ entry }}\"}}";
    for (String list : List.of("\"source\":\"['a','b','c','d','e','f','g']\",\"pageSize\":5",
      "\"source\":\"['a','b','c']\",\"flow\":{\"columns\":2,\"spacingX\":0.75,\"spacingY\":1.25,\"x\":-1,\"y\":0.5}",
      "\"source\":\"[]\"", "\"source\":\"'text'\"", "\"source\":\"missing.value\"", "\"source\":\"[viewer.health, 2, true]\"")) {
      JsonObject menu = JsonParser.parseString("{\"schemaVersion\":1,\"offset\":[0,0,3],\"components\":[{\"id\":\"list\",\"offset\":[1,2,3],"
        + "\"data\":{\"type\":\"list\",\"var\":\"entry\"," + list + "," + template + "}}]}").getAsJsonObject();
      MenuComponentData component = DocumentParsers.parseJson("list", menu.toString(), MenuDefinitionData.class)
        .getComponents().getFirst();
      for (int cap : new int[]{3, GlossConfig.current().menus().maxListEntries()}) {
        List<Object> placed = new ArrayList<>();
        for (ExpandedMenuComponent expanded : ListComponent.expand(component, PreviewScope.of(Map.of("viewer.health", 4D)), 0, cap)) {
          placed.add(new Placed(expanded.data().id(), expanded.data().offset(), expanded.scope().variable("entry")));
        }
        vectors.add("document", menu, "health", 4, "cap", cap, "placed", placed);
      }
    }
    return vectors;
  }

  private record Placed(String id, Vector offset, Object entry) {
  }

  private static PreviewVectors slider() {
    PreviewVectors vectors = PreviewVectors.topic("menu-slider");
    SliderComponentData slider = new SliderComponentData("volume", 10F, 50F, 4F, null, null, null);
    for (Object start : new Object[]{null, 0D, 10D, 12D, 48D, 90D, "text"}) {
      for (HoloClickTrigger trigger : HoloClickTrigger.values()) {
        SessionVariables variables = SessionVariables.of(start == null ? Map.of() : Map.of("volume", start), Map.of());
        vectors.add("min", 10, "max", 50, "step", 4, "start", start, "trigger", trigger, "value",
          SliderComponent.apply(slider, variables, trigger));
      }
    }
    return vectors;
  }

  private static PreviewVectors toggle() {
    PreviewVectors vectors = PreviewVectors.topic("menu-toggle");
    Gloss previous = null;
    boolean installed = false;
    try {
      Gloss gloss = CharacterizationSupport.bareGloss(CharacterizationSupport.server(Map.of()));
      CharacterizationSupport.setField(gloss.runtime(), "text", new TextPipeline(gloss));
      previous = CharacterizationSupport.installGloss(gloss);
      installed = true;
      for (String[] texts : new String[][]{{"on", "on"}, {"ON", "on"}, {"{{ session.mode }}", "on"}, {"{{ session.mode }}", "off"},
        {"on", null}, {"{{ session.level > 3 }}", "true"}, {"", ""}}) {
        vectors.add("condition", texts[0], "expected", texts[1], "mode", "on", "level", 4, "state", ToggleComponent.initialState(null,
          PreviewScope.of(Map.of("session.mode", "on", "session.level", 4D)), texts[0], texts[1]));
      }
    } catch (ReflectiveOperationException failure) {
      throw new IllegalStateException(failure);
    } finally {
      if (installed) {
        CharacterizationSupport.restoreGloss(previous);
      }
    }
    return vectors;
  }
}
