package art.arcane.gloss.indicator;

import art.arcane.gloss.GlossConfig;
import art.arcane.gloss.doc.DocumentParsers;
import art.arcane.gloss.editor.PreviewLooks;
import art.arcane.gloss.editor.PreviewScope;
import com.google.gson.JsonObject;
import art.arcane.gloss.editor.PreviewVectors;
import art.arcane.gloss.service.AdmissionBudget;
import art.arcane.volmlib.util.scheduling.SlidingWindowRateLimiter;
import org.bukkit.Location;
import org.bukkit.util.Vector;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

public final class PreviewProbe {
  private static final String REST = ",\"offset\":[0,0.7,0],\"motion\":{\"horizontalSpeed\":0.8,\"verticalSpeed\":1.3,"
    + "\"verticalAcceleration\":-0.93,\"spinDegreesPerSecond\":0},\"transform\":{\"startScale\":1,\"endScale\":0.82,\"fadeStartFraction\":0.68}}";

  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(motion(), amount(), joining(), looks());
  }

  private static PreviewVectors motion() {
    PreviewVectors topic = PreviewVectors.topic("damage-motion");
    DamageIndicatorSettingsDoc defaults = DamageIndicatorSettingsDoc.DEFAULTS;
    Location feet = new Location(null, 10.5D, 64.0D, -3.5D);
    long lifetime = defaults.limits().lifetimeMs();
    for (DamageIndicatorSettingsDoc.IndicatorPresentation look : List.of(defaults.damage().presentation(),
        defaults.healing().presentation(), look(2, -1, 4, 360, 0, 2, 1), look(1, 1, -1, 90, 1, 1, 0))) {
      for (long elapsed : new long[] {0, 50, 500, 1000, 1360, 2000, 2900, lifetime, lifetime + 500}) {
        for (double angle : new double[] {0, 2}) {
          DamageIndicatorTrajectory.Frame frame = DamageIndicatorTrajectory.sample(look.offset(), look.motion(),
              look.transform(), angle, elapsed / 1000D, lifetime / 1000D);
          Location at = DamageIndicatorsService.offsetFrom(feet, frame.x(), frame.y(), frame.z());
          topic.add("feet", feet.toVector(), "offset", look.offset(), "motion", look.motion(), "transform", look.transform(),
              "lifetimeMs", lifetime, "angle", angle, "elapsedMs", elapsed, "at", at.toVector(),
              "spin", frame.spinDegrees(), "scale", frame.scale(), "opacity", frame.opacity());
        }
      }
    }
    return topic;
  }

  private static DamageIndicatorSettingsDoc.IndicatorPresentation look(double across, double up, double upGain, double spin,
                                                                       double startScale, double endScale, double fadeStart) {
    return new DamageIndicatorSettingsDoc.IndicatorPresentation("", new Vector(0.1D, 0.7D, -0.2D),
        new DamageIndicatorSettingsDoc.Motion(across, up, upGain, spin),
        new DamageIndicatorSettingsDoc.Transform(startScale, endScale, fadeStart), List.of(), null, null);
  }

  private static PreviewVectors amount() {
    PreviewVectors topic = PreviewVectors.topic("damage-amount");
    for (double amount : new double[] {0, 0.05, 0.15, 0.25, 0.5, 1.005, 1.5, 2.5, 7, 9.995, 12.35, 0.0005, 1234.5, 99.95}) {
      for (int decimals = 0; decimals <= 4; decimals++) {
        topic.add("amount", amount, "decimals", decimals, "text", IndicatorTextFormat.format(amount, decimals));
      }
    }
    return topic;
  }

  /** Hits on two entities; a negative one heals. The numbers appear at a tick, for an entity, with an amount. */
  private static PreviewVectors joining() {
    PreviewVectors topic = PreviewVectors.topic("damage-joining");
    long[][] rapid = {{0, 0, 4}, {1, 0, 3}, {2, 1, 2}, {4, 0, 1}, {8, 0, 5}, {9, 1, 1}, {30, 0, 2}, {31, 0, 6}};
    long[][] steady = {{0, 0, 2}, {5, 0, 2}, {10, 0, 2}, {15, 0, 2}, {20, 0, 2}, {25, 0, 2}, {30, 0, 2}, {35, 0, 2}};
    long[][] healed = {{0, 0, 4}, {0, 1, 3}, {1, 0, -6}, {2, 1, -1}, {6, 0, -5}, {6, 1, 2}, {15, 0, 1}, {15, 1, 1}, {24, 0, 1}};
    int most = GlossConfig.current().indicators().maxActive();
    for (long[][] hits : new long[][][] {rapid, steady, healed}) {
      topic.add(shown(hits, limits(null, null, null, null, null, null), most));
      topic.add(shown(hits, limits(64, null, 0.05D, 0L, 1, null), most));
      topic.add(shown(hits, limits(64, null, 1.5D, 0L, 3, null), most));
      topic.add(shown(hits, limits(64, null, 0D, 200L, 1, null), most));
      topic.add(shown(hits, limits(2, null, 0D, 0L, 2, null), most));
      topic.add(shown(hits, limits(3, 300L, 0D, 0L, 2, null), most));
      topic.add(shown(hits, limits(64, null, 0D, 0L, 2, 1), most));
      topic.add(shown(hits, limits(64, 450L, 0D, 0L, 1, null), 1));
    }
    return topic;
  }

  private static DamageIndicatorSettingsDoc.Limits limits(Integer maxPerSecond, Long lifetimeMs, Double minimumDelta,
                                                          Long debounceMs, Integer aggregationTicks, Integer maxPendingSamples) {
    return new DamageIndicatorSettingsDoc.Limits(maxPerSecond, lifetimeMs, minimumDelta, null, null, debounceMs,
        aggregationTicks, maxPendingSamples);
  }

  private static Object[] shown(long[][] hits, DamageIndicatorSettingsDoc.Limits limits, int maxActive) {
    long[] clock = {0};
    IndicatorGates gates = new IndicatorGates(new SlidingWindowRateLimiter(1000, () -> clock[0]));
    double[] health = {100, 100};
    Map<Integer, Sample> open = new LinkedHashMap<>();
    List<Live> live = new ArrayList<>();
    List<long[]> shown = new ArrayList<>();
    long last = hits[hits.length - 1][0] + limits.aggregationTicks();
    for (long tick = 0; tick <= last; tick++) {
      long now = tick * 50;
      clock[0] = now;
      if (tick % DamageIndicatorsService.DRIVER_INTERVAL_TICKS == 0) {
        gates.expireDebounce(now);
        live.removeIf(number -> number.closed(now));
      }
      for (int entity : List.copyOf(open.keySet())) {
        Sample sample = open.get(entity);
        if (sample.due() > tick) {
          continue;
        }
        open.remove(entity);
        double amount = IndicatorGates.amount(sample.damage(), sample.before(), health[entity]);
        if (!gates.finish(new UUID(0, entity), sample.lease()) || !IndicatorGates.counts(amount, limits)
            || !gates.passes(limits.maxPerSecond(), now)) {
          continue;
        }
        AdmissionBudget.Lease lease = gates.show(limits, maxActive);
        if (lease != null) {
          live.add(new Live(lease, now + limits.lifetimeMs()));
          shown.add(new long[] {tick, entity, (long) amount});
        }
      }
      for (long[] hit : hits) {
        if (hit[0] != tick) {
          continue;
        }
        int entity = (int) hit[1];
        UUID id = new UUID(0, entity);
        AdmissionBudget.Lease lease = gates.begin(id, limits);
        if (lease != null && gates.admits(id, limits.maxPerSecond(), limits.debounceMs(), now)) {
          open.put(entity, new Sample(lease, tick + limits.aggregationTicks(), hit[2] > 0, health[entity]));
        } else if (lease != null) {
          gates.finish(id, lease);
        }
        health[entity] -= hit[2];
      }
    }
    return new Object[] {"hits", hits, "limits", limits, "maxActive", maxActive, "shown", shown};
  }

  private record Sample(AdmissionBudget.Lease lease, long due, boolean damage, double before) {
  }

  private record Live(AdmissionBudget.Lease lease, long expiresAtMs) {
    private boolean closed(long nowMs) {
      if (expiresAtMs > nowMs) {
        return false;
      }
      lease.close();
      return true;
    }
  }

  private static PreviewVectors looks() {
    PreviewVectors vectors = PreviewVectors.topic("damage-looks");
    for (String part : List.of("damage", "healing")) {
      JsonObject document = PreviewLooks.document("{\"schemaVersion\":4,\"revision\":1,\"" + part
        + "\":{\"when\":\"viewer.health > 1.5\",\"presentation\":{\"format\":\"base\"" + REST + ",<looks>}}",
        "\"presentation\":{\"format\":\"<id>\"" + REST);
      DamageIndicatorConditionPlan plan = DamageIndicatorConditionPlan.compile(
        DocumentParsers.parseJson("damage", document.toString(), DamageIndicatorSettingsDoc.class));
      PreviewLooks.add(vectors, part, document, scope -> {
        DamageIndicatorSettingsDoc.IndicatorPresentation shown = plan.select(part.equals("damage"), scope, PreviewScope.IGNORED);
        return shown == null ? null : shown.format().equals("base") ? "" : shown.format();
      });
    }
    return vectors;
  }
}
