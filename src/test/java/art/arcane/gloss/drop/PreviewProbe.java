package art.arcane.gloss.drop;

import art.arcane.gloss.GlossConfig;
import art.arcane.gloss.doc.DocumentParsers;
import art.arcane.gloss.editor.PreviewLooks;
import art.arcane.gloss.editor.PreviewScope;
import com.google.gson.JsonObject;
import art.arcane.gloss.editor.PreviewVectors;
import org.bukkit.Material;
import org.bukkit.util.Vector;
import org.joml.Matrix3f;
import org.joml.Quaternionf;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

public final class PreviewProbe {
  private static final UUID ITEM = UUID.fromString("12345678-1234-4abc-8def-0123456789ab");
  private static final UUID OTHER = UUID.fromString("00000000-0000-4000-8000-00000000002a");
  private static final Path EXAGGERATED = Path.of("src/main/resources/examples/real-drops/exaggerated-animation.json");

  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(stack(), spin(), landing(), ground(), geometry(), physics(), flight(), engine(), clips(), script(), looks());
  }

  private static PreviewVectors stack() {
    PreviewVectors topic = PreviewVectors.topic("drop-stack");
    for (int amount : new int[] {1, 2, 16, 17, 32, 33, 48, 49, 64}) {
      for (int maximum : new int[] {1, 3, 9}) {
        topic.add("amount", amount, "stackSize", 64, "maximum", maximum, "models",
            RealDropModel.visualCount(amount, 64, maximum));
      }
    }
    topic.add("amount", 8, "stackSize", 1, "maximum", 5, "models", RealDropModel.visualCount(8, 1, 5));
    for (int index = 0; index < 7; index++) {
      topic.add("index", index, "spread", 0.5, "offset", RealDropModel.offset(index, 0.5F));
    }
    return topic;
  }

  private static PreviewVectors spin() {
    PreviewVectors topic = PreviewVectors.topic("drop-spin");
    for (String style : new String[] {"{}", "{\"motion\":{\"speedMultiplier\":1.5,\"degreesPerSecondX\":120,\"degreesPerSecondY\":-40,"
        + "\"degreesPerSecondZ\":75,\"variance\":1}}"}) {
      for (UUID item : new UUID[] {ITEM, OTHER}) {
        for (int bounce = 0; bounce < 4; bounce++) {
          topic.add("item", item, "bounce", bounce, "style", style, "spin", RealDropModel.spin(item, bounce, config(style).motion()));
        }
      }
    }
    return topic;
  }

  private static PreviewVectors landing() {
    PreviewVectors topic = PreviewVectors.topic("drop-landing");
    for (UUID item : new UUID[] {ITEM, OTHER, new UUID(7, 11)}) {
      for (RealDropModel.ModelKind kind : RealDropModel.ModelKind.values()) {
        for (String style : new String[] {"{}", "{\"landing\":{\"mode\":\"NATURAL\",\"tiltDegrees\":12,\"randomYaw\":false}}",
            "{\"landing\":{\"mode\":\"NATURAL\",\"tiltDegrees\":30}}", "{\"landing\":{\"mode\":\"flat\"}}",
            "{\"landing\":{\"mode\":\"FLAT\",\"randomYaw\":false}}", "{\"landing\":{\"mode\":\"UPRIGHT\",\"tiltDegrees\":12}}"}) {
          GlossConfig.RealDrops.Landing landing = config(style).landing();
          Quaternionf rotation = RealDropModel.landingRotation(item, kind, landing);
          topic.add("item", item, "kind", kind, "style", style, "angles", RealDropModel.landing(item, kind, landing),
              "rotation", rows(rotation), "base", rows(RealDropModel.baseRotation(kind)),
              "second", rows(RealDropModel.indexedRotation(rotation, 1)));
        }
      }
    }
    return topic;
  }

  private static PreviewVectors ground() {
    PreviewVectors topic = PreviewVectors.topic("drop-ground");
    Quaternionf[] rotations = {new Quaternionf(), new Quaternionf().rotateXYZ(0.4F, 1.1F, -0.7F),
        new Quaternionf().rotateXYZ(2.4F, -1.9F, 0.3F), new Quaternionf().rotateXYZ(1.5F, 0.2F, 1.4F),
        new Quaternionf().rotateXYZ(0.004F, 0.9F, 0F), new Quaternionf().rotateXYZ(-1.4F, 0.2F, 0.1F)};
    double[][] steps = {{0, 0}, {0.05, 0}, {0.02, -0.11}, {0.3, 0.2}};
    for (String style : new String[] {"{}", "{\"scale\":{\"defaultScale\":0.7},\"motion\":{\"groundRollMultiplier\":1.6},"
        + "\"landing\":{\"faceAttraction\":0.3,\"movingFaceAttraction\":0.05,\"alignmentDegrees\":4}}"}) {
      GlossConfig.RealDrops config = config(style);
      for (Quaternionf rotation : rotations) {
        for (double[] step : steps) {
          RealDropModel.BlockRoll roll = RealDropAnimationEngine.roll(RealDropModel.ModelKind.BLOCK, rotation,
              RealDropAnimationInput.of(1, true, true, false, false, false, step[0], step[1], new Vector(step[0], 0, step[1]), 0), config);
          topic.add("style", style, "rotation", rows(rotation), "step", step, "rolled", rows(roll.rotation()), "aligned", roll.aligned(),
              "broad", rows(RealDropModel.broadFaceAlignedRotation(rotation)), "halfHeight",
              RealDropModel.verticalHalfExtent(RealDropModel.scale(RealDropModel.ModelKind.BLOCK, config.scale()), rotation));
        }
      }
    }
    return topic;
  }

  private static PreviewVectors geometry() {
    PreviewVectors topic = PreviewVectors.topic("drop-geometry");
    for (Material material : new Material[] {Material.STONE, Material.OAK_SLAB, Material.RED_CARPET,
        Material.STONE_PRESSURE_PLATE, Material.SNOW, Material.CAKE, Material.LANTERN, Material.SOUL_LANTERN,
        Material.CANDLE, Material.RED_CANDLE, Material.RED_BED, Material.OAK_SAPLING, Material.DIAMOND,
        Material.TRIDENT, Material.SHIELD}) {
      boolean block = !List.of(Material.DIAMOND, Material.TRIDENT, Material.SHIELD).contains(material);
      RealDropModel.ModelKind kind = RealDropModel.modelKind(material.name(), block);
      Quaternionf rotation = new Quaternionf().rotateXYZ(0.4F, 1.1F, -0.7F);
      topic.add("material", material.name(), "block", block, "kind", kind,
          "geometry", RealDropModel.blockGeometry(material),
          "airborne", RealDropModel.yOffset(material, kind, 0.4F, rotation, false), "size", new double[] {0.4, 0.6, 0.4},
          "halfHeight", RealDropModel.verticalHalfExtent(RealDropModel.blockGeometry(material), 0.4F, 0.6F, 0.4F, rotation),
          "rotation", rows(rotation));
    }
    return topic;
  }

  private static PreviewVectors physics() {
    PreviewVectors topic = PreviewVectors.topic("drop-physics");
    String[] settings = {"{\"enabled\":true}", "{\"enabled\":true,\"gravityMultiplier\":2.5,\"bounce\":0.6}",
        "{\"enabled\":true,\"gravityMultiplier\":0}",
        "{\"enabled\":true,\"gravityMultiplier\":0.5,\"waterBuoyancy\":0.8,\"waterDrag\":0.25}"};
    for (String physics : settings) {
      GlossConfig.RealDrops.Physics values = config("{\"physics\":" + physics + "}").physics();
      for (boolean onGround : new boolean[] {false, true}) {
        for (boolean wasOnGround : new boolean[] {false, true}) {
          for (boolean inWater : new boolean[] {false, true}) {
            for (double last : new double[] {-0.4, -0.05}) {
              DropPhysics.Step step = DropPhysics.step(new Vector(0.1, onGround ? 0 : -0.2, -0.05), values, onGround,
                  wasOnGround, last, inWater, 2);
              topic.add("physics", physics, "velocity", new double[] {0.1, onGround ? 0 : -0.2, -0.05},
                  "onGround", onGround, "wasOnGround", wasOnGround, "lastVelocityY", last, "inWater", inWater,
                  "ticks", 2, "after", step.velocity(), "bounced", step.bounced(),
                  "rebounded", DropPhysics.rebounded(onGround, last, step.velocity().getY()));
            }
          }
        }
      }
    }
    return topic;
  }

  /** The game's own {@code ItemEntity.tick} on flat ground at height zero, read from the 26.4.1 client. */
  private static PreviewVectors flight() {
    PreviewVectors topic = PreviewVectors.topic("item-flight");
    double[][] throwsFrom = {{1.32, 0, 0.1, 0.3}, {1.32, 0.02, 0.25, 0.15}, {0.4, 0.05, 0, 0}};
    for (double[] start : throwsFrom) {
      for (boolean water : new boolean[] {false, true}) {
        double x = 0;
        double y = start[0];
        double z = 0;
        Vector speed = new Vector(start[1], start[2], start[3]);
        boolean onGround = false;
        List<Object> path = new ArrayList<>();
        for (int tick = 1; tick <= 60; tick++) {
          if (water && y < 1.0D - 0.1F) {
            speed.setX(speed.getX() * 0.99F);
            speed.setY(speed.getY() + (speed.getY() < 0.06F ? 5.0E-4F : 0));
            speed.setZ(speed.getZ() * 0.99F);
          } else {
            speed.setY(speed.getY() - 0.04D);
          }
          double sideways = speed.getX() * speed.getX() + speed.getZ() * speed.getZ();
          if (!onGround || sideways > 1.0E-5F || tick % 4 == 0) {
            x += speed.getX();
            z += speed.getZ();
            onGround = y + speed.getY() <= 0 && speed.getY() < 0;
            y = onGround ? 0 : y + speed.getY();
            if (onGround) {
              speed.setY(0);
            }
            float air = 0.98F;
            float ground = onGround ? air * 0.6F : air;
            speed.setX(speed.getX() * ground);
            speed.setY(speed.getY() * air);
            speed.setZ(speed.getZ() * ground);
          }
          path.add(new double[] {x, y, z, speed.getX(), speed.getY(), speed.getZ(), onGround ? 1 : 0});
        }
        topic.add("height", start[0], "speed", new double[] {start[1], start[2], start[3]},
            "waterHeight", water ? 1 : 0, "path", path);
      }
    }
    return topic;
  }

  private static PreviewVectors engine() {
    PreviewVectors topic = PreviewVectors.topic("drop-engine");
    String[] settings = {"{}", "{\"landing\":{\"mode\":\"UPRIGHT\",\"settleDelayTicks\":0,\"transitionTicks\":7}}",
        "{\"landing\":{\"mode\":\"FLAT\",\"randomYaw\":false},\"limits\":{\"updateIntervalTicks\":3,\"settledPollIntervalTicks\":30}}",
        "{\"motion\":{\"tumble\":false}}", "{\"motion\":{\"velocityInfluence\":9,\"submergedSpinMultiplier\":0.2}}"};
    for (String style : settings) {
      GlossConfig.RealDrops config = config(style);
      for (RealDropModel.ModelKind kind : RealDropModel.ModelKind.values()) {
        for (boolean water : new boolean[] {false, true}) {
          topic.add("style", style, "kind", kind, "item", ITEM, "polls", polls(config, kind, water));
        }
      }
    }
    return topic;
  }

  private static List<Object> polls(GlossConfig.RealDrops config, RealDropModel.ModelKind kind, boolean water) {
    RealDropAnimationState state = new RealDropAnimationState(RealDropModel.baseRotation(kind),
        RealDropModel.spin(ITEM, 0, config.motion()), false);
    List<Object> polls = new ArrayList<>();
    int ticks = config.limits().updateIntervalTicks();
    boolean wasSupported = false;
    double lastSpeedY = 0;
    for (int poll = 0; poll < 26; poll++) {
      boolean onGround = poll == 6 || poll >= 10;
      boolean bounced = poll == 6;
      boolean submerged = water && poll >= 3 && poll < 8;
      double speedY = onGround ? 0 : poll < 6 ? -0.08 * (poll + 1) : 0.3 - 0.1 * (poll - 6);
      double speedX = poll < 16 ? 0.12 / (1 + Math.max(0, poll - 9)) : 0;
      double moved = speedX * ticks;
      RealDropAnimationInput input = RealDropAnimationInput.of(ticks, onGround, wasSupported, submerged, false, bounced,
          moved, moved * 0.5, new Vector(speedX, speedY, speedX * 0.5), lastSpeedY);
      RealDropAnimationFrame frame = RealDropAnimationEngine.advance(ITEM, kind, state, input, config);
      polls.add(List.of(List.of(ticks, onGround, wasSupported, submerged, bounced, moved, moved * 0.5, speedX, speedY, speedX * 0.5,
              lastSpeedY),
          List.of(frame.phase().name(), frame.stateTicks(), frame.impactSpeed(), frame.settled(), frame.pollDelayTicks(),
              frame.interpolationTicks()), rows(frame.rotation())));
      wasSupported = input.supported();
      lastSpeedY = speedY;
    }
    return polls;
  }

  private static PreviewVectors clips() {
    PreviewVectors topic = PreviewVectors.topic("drop-clips");
    GlossConfig.RealDrops config;
    try {
      config = DocumentParsers.parseJson("exaggerated", Files.readString(EXAGGERATED), RealDropSettingsDoc.class).toConfig(true);
    } catch (IOException failure) {
      throw new UncheckedIOException(failure);
    }
    RealDropAnimationPlan plan = RealDropAnimationPlan.compile(config.animation());
    for (String material : new String[] {"DIAMOND", "STONE", "OAK_SLAB"}) {
      for (GlossConfig.RealDrops.AnimationTrigger trigger : GlossConfig.RealDrops.AnimationTrigger.values()) {
        for (double tick : new double[] {0, 1, 2.5, 5, 10, 20, 40, 100}) {
          topic.add("material", material, "trigger", trigger, "tick", tick, "sample", plan.sample(material, trigger, tick));
        }
      }
    }
    return topic;
  }

  private static PreviewVectors script() {
    PreviewVectors topic = PreviewVectors.topic("drop-script");
    String script = "{\"enabled\":true,\"vars\":{\"wave\":\"sin(t * pi)\",\"lost\":\"1 / (amount - 40)\"},"
        + "\"offset\":{\"x\":\"wave * 0.5 + lost\",\"y\":\"height * 10\",\"z\":\"speed\"},"
        + "\"rotation\":{\"x\":\"age * 100\",\"y\":\"index * 90 + random\",\"z\":\"stateTime / (bounces - 7)\"},"
        + "\"scale\":{\"x\":\"materialIs('stone') ? 2 : -1\",\"y\":\"materialMatches('*_SLAB') ? 0.5 : 1\",\"z\":\"count * 20\"},"
        + "\"glow\":\"inWater ? '#80ff0000' : onGround ? '#00ff00' : ''\",\"visible\":\"phase != 'SETTLED' || skyLight > 3\"}";
    RealDropScriptPlan plan = RealDropScriptPlan.compile(config("{\"script\":" + script + "}").script());
    List<RealDropScriptPlan.RealDropScriptContext> contexts = List.of(
        new RealDropScriptPlan.RealDropScriptContext(0.25, 5, 0, 1, 1, false, false, "AIRBORNE", 0.2, 0, false, false, 0,
            0.1, -0.4, 0.05, 0.3, 15, 15, 0.25, "STONE", RealDropModel.ModelKind.BLOCK),
        new RealDropScriptPlan.RealDropScriptContext(1.5, 30, 2, 3, 40, true, false, "ROLLING", 0.4, 0.7, false, false, 7,
            0.12, 0, -0.08, 2.5, 7, 0, 0.75, "OAK_SLAB", RealDropModel.ModelKind.THIN),
        new RealDropScriptPlan.RealDropScriptContext(9, 180, 1, 2, 16, true, true, "SETTLED", 4, 0.4, true, false, 3,
            0, 0, 0, 0, 0, 2, 0.5, "DIAMOND", RealDropModel.ModelKind.FLAT));
    for (RealDropScriptPlan.RealDropScriptContext context : contexts) {
      topic.add("script", script, "context", context, "sample", plan.sample(context));
    }
    return topic;
  }

  private static GlossConfig.RealDrops config(String presentation) {
    return DocumentParsers.parseJson("probe", "{\"schemaVersion\":" + RealDropSettingsDoc.CURRENT_SCHEMA_VERSION
        + ",\"revision\":1,\"presentation\":" + presentation + "}", RealDropSettingsDoc.class).toConfig(true);
  }

  private static double[] rows(Quaternionf rotation) {
    Matrix3f matrix = new Matrix3f().set(new Quaternionf(rotation).normalize());
    return new double[] {matrix.m00(), matrix.m10(), matrix.m20(), matrix.m01(), matrix.m11(), matrix.m21(),
        matrix.m02(), matrix.m12(), matrix.m22()};
  }

  private static PreviewVectors looks() {
    PreviewVectors vectors = PreviewVectors.topic("drop-looks");
    JsonObject document = PreviewLooks.document("{\"schemaVersion\":4,\"revision\":1,\"presentation\":{},<looks>}", "\"presentation\":{}");
    RealDropConditionPlan plan = RealDropConditionPlan.compile(
      DocumentParsers.parseJson("drops", document.toString(), RealDropSettingsDoc.class), true, PreviewScope.IGNORED);
    PreviewLooks.add(vectors, "", document, scope -> {
      String id = plan.select(scope).id();
      return id.equals("base") ? "" : id;
    });
    return vectors;
  }
}
