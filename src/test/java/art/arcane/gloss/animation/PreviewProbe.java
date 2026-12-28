package art.arcane.gloss.animation;

import art.arcane.gloss.animation.clip.Easing;
import art.arcane.gloss.editor.PreviewVectors;

import java.util.ArrayList;
import java.util.List;

/** The plugin's animation frames and easings for the web editor's comparison. */
public final class PreviewProbe {
  private PreviewProbe() {
  }

  public static List<PreviewVectors> topics() {
    return List.of(frames(), easings());
  }

  private static PreviewVectors frames() {
    PreviewVectors vectors = PreviewVectors.topic("animation-frame");
    long[] times = {0, 49, 50, 51, 149, 150, 499, 500, 1_000, 7_777, 1_790_000_000_123L};
    for (String mode : List.of("ascend", "Descend", "ascend_descend", "RANDOM")) {
      for (int count : new int[]{1, 2, 5}) {
        for (long intervalMs : new long[]{0, 1, 50, 150, 333, 90_000}) {
          List<String> frames = new ArrayList<>(count);
          for (int index = 0; index < count; index++) {
            frames.add("frame " + index);
          }
          AnimationClip clip = new AnimationDoc(AnimationDoc.CURRENT_SCHEMA_VERSION, 1, mode, intervalMs, frames, null).toClip("arrows-2");
          List<Integer> shown = new ArrayList<>(times.length);
          for (long time : times) {
            shown.add(clip.frameIndexAt(time));
          }
          vectors.add("id", clip.id(), "mode", mode, "intervalMs", intervalMs, "frames", frames,
            "times", times, "shown", shown);
        }
      }
    }
    return vectors;
  }

  private static PreviewVectors easings() {
    PreviewVectors vectors = PreviewVectors.topic("easing");
    for (String source : List.of("linear", "HOLD", "ease_in", "ease_out", "ease_in_out", "back_out")) {
      for (double progress : new double[]{-0.5, 0, 0.1, 0.25, 0.5, 0.75, 0.9, 1, 1.5}) {
        vectors.add("easing", source, "progress", progress, "value", Easing.parse(source).apply(progress));
      }
    }
    return vectors;
  }
}
