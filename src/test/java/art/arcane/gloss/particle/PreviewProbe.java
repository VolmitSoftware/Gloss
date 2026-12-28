package art.arcane.gloss.particle;

import art.arcane.gloss.GlossConfig;
import art.arcane.gloss.api.ParticleAnchor;
import art.arcane.gloss.api.ParticleLayer;
import art.arcane.gloss.editor.PreviewVectors;
import art.arcane.gloss.api.IconTextAlignment;
import art.arcane.gloss.text.TextDisplayLayout;
import org.bukkit.World;
import org.bukkit.util.Vector;

import java.lang.reflect.Proxy;
import java.util.ArrayList;
import java.util.List;

public final class PreviewProbe {
  private static final GlossConfig.Particles CONFIG = GlossConfig.current().particles();

  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(geometry(), world(), frame(), pattern(), due(), budget(), text(), spans());
  }

  private static PreviewVectors geometry() {
    PreviewVectors topic = PreviewVectors.topic("particle-geometry");
    ParticleRect rect = new ParticleRect(0.2, 0.5, 0, 1.7, 0.5, 0.4);
    ParticleRect small = new ParticleRect(-1, 0, 0.3, 0.2, 0.2, 0);
    for (String type : new String[] {"point", "filledPlane", "glyphFill", "cuboid", "letterBounds", "glyphOutline", "outline"}) {
      for (double spacing : new double[] {0.15, 0.4}) {
        for (double padding : new double[] {0, 0.1}) {
          geometry(topic, new ParticleLayer.Geometry(type, null, null, null, null, null, null, padding, spacing),
              List.of(rect, small), CONFIG.maxCachedSamplesPerLayer());
        }
      }
      geometry(topic, new ParticleLayer.Geometry(type, null, null, null, 1.2, 0.6, 0.4, 0.0, 0.3), List.of(), 9);
    }
    ParticleAnchor from = ParticleAnchor.of(new Vector(0, 0, 0));
    ParticleAnchor to = ParticleAnchor.of(new Vector(1, 2, -1));
    ParticleAnchor third = ParticleAnchor.of(new Vector(1, 2, 1));
    geometry(topic, new ParticleLayer.Geometry("line", from, to, null, null, null, null, null, 0.4), List.of(), CONFIG.maxCachedSamplesPerLayer());
    geometry(topic, new ParticleLayer.Geometry("line", from, from, null, null, null, null, null, 0.4), List.of(), CONFIG.maxCachedSamplesPerLayer());
    geometry(topic, new ParticleLayer.Geometry("polyline", null, null, List.of(from, to, third), null, null, null, null, 0.7),
        List.of(), CONFIG.maxCachedSamplesPerLayer());
    return topic;
  }

  private static void geometry(PreviewVectors topic, ParticleLayer.Geometry geometry, List<ParticleRect> targets, int maximum) {
    topic.add("type", geometry.type(), "from", geometry.from(), "to", geometry.to(), "points", geometry.points(),
        "width", geometry.width(), "height", geometry.height(), "depth", geometry.depth(), "padding", geometry.padding(),
        "spacing", geometry.spacing(), "targets", targets, "maximum", maximum, "sampled",
        ParticleGeometrySampler.sample(geometry, targets, maximum));
  }

  private static PreviewVectors world() {
    PreviewVectors topic = PreviewVectors.topic("particle-world");
    ParticleAnchor viewer = ParticleAnchor.of(new Vector(0, 65, 0));
    ParticleAnchor target = ParticleAnchor.of(new Vector(5, 66, 2));
    ParticleAnchor gone = ParticleAnchor.of(new Vector(99, 99, 99));
    for (List<ParticleAnchor> points : List.of(List.of(viewer, target), List.of(viewer, target, viewer), List.of(viewer, gone))) {
      ParticleLayer.Geometry geometry = points.size() == 2
          ? new ParticleLayer.Geometry("line", points.get(0), points.get(1), null, null, null, null, null, 1.0)
          : new ParticleLayer.Geometry("polyline", null, null, points, null, null, null, null, 1.0);
      for (int maximum : new int[] {4, CONFIG.maxCachedSamplesPerLayer()}) {
        topic.add("type", geometry.type(), "anchors", points.stream().map(ParticleAnchor::position).toList(), "gone",
            points.contains(gone), "spacing", 1, "maximum", maximum, "sampled", ParticleGeometrySampler.sampleWorld(geometry,
                anchor -> anchor.position().getX() == 99 ? null : anchor.position(), maximum));
      }
    }
    topic.add("type", "outline", "anchors", List.of(), "gone", false, "spacing", 1, "maximum", CONFIG.maxCachedSamplesPerLayer(), "sampled",
        ParticleGeometrySampler.sampleWorld(new ParticleLayer.Geometry("outline", null, null, null, 1.0, 1.0, null, null, 1.0),
            ParticleAnchor::position, CONFIG.maxCachedSamplesPerLayer()));
    return topic;
  }

  private static PreviewVectors frame() {
    PreviewVectors topic = PreviewVectors.topic("particle-frame");
    World world = (World) Proxy.newProxyInstance(PreviewProbe.class.getClassLoader(), new Class<?>[] {World.class},
        (proxy, method, arguments) -> null);
    ParticleFrame frame = new ParticleFrame(new org.bukkit.Location(world, 10, 65, -4), new Vector(2, 0, 2),
        new Vector(0, 3, 0), new Vector(1, 0, -1));
    for (String layer : new String[] {"behind", "front", "center"}) {
      ParticleLayer.Placement placement = new ParticleLayer.Placement(layer, 0.25, new Vector(0.1, 0.2, 0.3));
      topic.add("origin", new Vector(10, 65, -4), "right", frame.right(), "up", frame.up(), "back", frame.back(),
          "layer", layer, "depth", 0.25, "offset", placement.offset(), "local", new Vector(1, -0.5, 0.2),
          "at", frame.world(new Vector(1, -0.5, 0.2), placement).toVector(), "direction", frame.direction(new Vector(1, -0.5, 0.2)));
    }
    return topic;
  }

  private static PreviewVectors pattern() {
    PreviewVectors topic = PreviewVectors.topic("particle-pattern");
    for (int size : new int[] {0, 3, 10, 41}) {
      List<Vector> samples = new ArrayList<>();
      for (int index = 0; index < size; index++) {
        samples.add(new Vector(index, 0, 0));
      }
      for (String pattern : new String[] {"steady", "chase", "scan", "corners", "pulse", "twinkle"}) {
        for (long seed : new long[] {0, 7, -3, 1234567}) {
          for (long tick : new long[] {0, 1, 7, 19, 40321}) {
            topic.add("samples", size, "pattern", pattern, "periodTicks", 20, "seed", seed, "tick", tick, "shown",
                ParticlePattern.select(samples, new ParticleLayer.Emission(4, pattern, 20, seed), tick).stream()
                    .map(Vector::getBlockX).toList());
          }
        }
      }
    }
    return topic;
  }

  private static PreviewVectors due() {
    PreviewVectors topic = PreviewVectors.topic("particle-due");
    long[] ticks = {0, 1, 3, 4, 5, 9, 2, 3, 6, 7};
    for (int interval : new int[] {1, 4}) {
      ParticleCadence cadence = new ParticleCadence();
      ParticleLayer layer = layer(interval);
      List<Boolean> emitted = new ArrayList<>();
      for (long tick : ticks) {
        boolean due = cadence.isDue(layer, tick);
        emitted.add(due);
        if (due) {
          cadence.emitted(layer, tick);
        }
      }
      topic.add("intervalTicks", interval, "ticks", ticks, "emitted", emitted);
    }
    return topic;
  }

  private static PreviewVectors budget() {
    PreviewVectors topic = PreviewVectors.topic("particle-budget");
    long[][] requests = {{1, 0, 100}, {1, 0, 50}, {1, 1, 60}, {1, 1, 90}, {2, 0, 200}, {2, 1, 10}, {2, 0, 0}, {1, 0, 5}};
    for (int[] limits : new int[][] {{CONFIG.samplesPerTick(), CONFIG.samplesPerViewerPerTick()},
        {150, CONFIG.samplesPerViewerPerTick()}}) {
      ParticleService.Budget global = new ParticleService.Budget();
      ParticleService.Budget[] viewers = {new ParticleService.Budget(), new ParticleService.Budget()};
      List<Object> steps = new ArrayList<>();
      for (long[] request : requests) {
        steps.add(List.of(request[0], request[1], request[2], ParticleService.admit(global, viewers[(int) request[1]],
            request[0], (int) request[2], limits[0], limits[1])));
      }
      topic.add("serverLimit", limits[0], "viewerLimit", limits[1], "steps", steps);
    }
    return topic;
  }

  private static PreviewVectors text() {
    PreviewVectors topic = PreviewVectors.topic("particle-text");
    for (String text : new String[] {"Hello World", "ill", "§lBold§c text", "two\nlines here", "WWW\r\n\u2028i", "é ñ ¿ 中",
        "a&x&f&f&0&0&0&0b", "one two three four five", "Supercalifragilistic word", "", "tab\u0007bell"}) {
      for (IconTextAlignment alignment : IconTextAlignment.values()) {
        for (int width : new int[] {TextDisplayLayout.FULL_WIDTH, 40}) {
          ParticleTextLayout.TextStyle style = new ParticleTextLayout.TextStyle(width, alignment);
          topic.add("text", text, "scale", 1.5, "lineWidth", width, "alignment", alignment,
              "bounds", ParticleTextLayout.styledTextBounds(text, 1.5, style),
              "lines", ParticleTextLayout.styledLineBounds(text, 1.5, style));
        }
      }
    }
    return topic;
  }

  private static PreviewVectors spans() {
    PreviewVectors topic = PreviewVectors.topic("particle-spans");
    for (String authored : new String[] {"Say <particles:glow>hello there</particles> you",
        "<particles:glow>é</particles> and <particles:Glow>§lbig one</particles>", "<particles:other>x</particles>"}) {
      ParticleText.Rendered rendered = ParticleText.render(authored, value -> value);
      for (boolean letters : new boolean[] {true, false}) {
        for (int width : new int[] {TextDisplayLayout.FULL_WIDTH, 50}) {
          topic.add("text", authored, "scale", 1, "perLetter", letters, "lineWidth", width, "bounds",
              ParticleTextLayout.styledBounds(rendered, "glow", 1, letters,
                  new ParticleTextLayout.TextStyle(width, IconTextAlignment.LEFT)));
        }
      }
    }
    return topic;
  }

  private static ParticleLayer layer(int interval) {
    return new ParticleLayer("probe", new ParticleLayer.Target("local", null, null, null),
        new ParticleLayer.Geometry("point", null, null, null, null, null, null, null, null), null,
        new ParticleLayer.ParticleSpec("minecraft:flame", null, null, null, null, null, null, null),
        new ParticleLayer.Emission(interval, null, null, null), 0, null, null);
  }
}
