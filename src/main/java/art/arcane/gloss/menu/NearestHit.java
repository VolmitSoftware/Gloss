package art.arcane.gloss.menu;

import java.util.List;
import java.util.OptionalDouble;
import java.util.function.Function;

/** The first thing a look runs into, at most {@code limit} blocks away; the earlier one wins a tie. */
public record NearestHit<T>(T target, double distance) {
  public static <T> NearestHit<T> of(List<T> targets, Function<T, OptionalDouble> distances, double limit) {
    NearestHit<T> nearest = null;
    for (T target : targets) {
      OptionalDouble distance = distances.apply(target);
      if (distance.isEmpty() || distance.getAsDouble() > limit) {
        continue;
      }
      if (nearest == null || distance.getAsDouble() < nearest.distance()) {
        nearest = new NearestHit<>(target, distance.getAsDouble());
      }
    }
    return nearest;
  }
}
