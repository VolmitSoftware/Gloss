package art.arcane.gloss.sky;

import art.arcane.gloss.editor.PreviewVectors;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    PreviewVectors fade = PreviewVectors.topic("sky-fade");
    long[][] turns = {{1000, 13000, 40}, {23000, 1000, 40}, {6000, 18000, 40}, {6000, 18001, 40}, {0, 0, 20},
        {1000, 18000, 0}, {-500, 49000, 40}};
    for (long[] turn : turns) {
      for (int elapsed : new int[] {-3, 0, 1, 10, 20, 39, 40, 50}) {
        fade.add("from", turn[0], "to", turn[1], "fadeTicks", turn[2], "elapsedTicks", elapsed, "time",
            SkyFade.timeAt(turn[0], turn[1], (int) turn[2], elapsed));
      }
    }
    PreviewVectors owners = PreviewVectors.topic("sky-owners");
    SkyOwnershipStack stack = new SkyOwnershipStack();
    UUID player = new UUID(0, 1);
    List<List<Object>> steps = new ArrayList<>();
    for (SkyOverride claim : new SkyOverride[] {new SkyOverride("night", 18000L, null, null, 40),
        new SkyOverride("rain", null, "rain", null, 5), new SkyOverride("noon", 6000L, "clear", null, 20),
        new SkyOverride("night", 17000L, null, null, 10)}) {
      stack.push(player, claim);
      steps.add(step("push", claim.purpose(), claim.time(), claim.weather(), claim.fadeTicks()));
      owners.add("steps", new ArrayList<>(steps), "sky", stack.effective(player).orElse(null));
    }
    for (String purpose : new String[] {"gone", "noon", "night", "rain"}) {
      stack.release(player, purpose);
      steps.add(step("release", purpose, null, null, 0));
      owners.add("steps", new ArrayList<>(steps), "sky", stack.effective(player).orElse(null));
    }
    return List.of(fade, owners);
  }

  private static List<Object> step(String kind, String purpose, Long time, String weather, int fadeTicks) {
    List<Object> step = new ArrayList<>();
    step.add(kind);
    step.add(purpose);
    step.add(time);
    step.add(weather);
    step.add(fadeTicks);
    return step;
  }
}
