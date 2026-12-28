package art.arcane.gloss.particle;

import art.arcane.gloss.api.ParticleLayer;
import org.bukkit.util.Vector;

import java.util.ArrayList;
import java.util.List;

/** Which of a layer's sampled points one tick shows. */
final class ParticlePattern {
    private ParticlePattern() {
    }

    static List<Vector> select(List<Vector> samples, ParticleLayer.Emission emission, long tick) {
        if (samples.isEmpty() || emission.pattern().equals("steady")) {
            return samples;
        }
        int size = samples.size();
        int phase = (int) Math.floorMod(tick + emission.seed(), emission.periodTicks());
        return switch (emission.pattern()) {
            case "chase", "scan" -> List.of(samples.get((int) ((long) phase * size / emission.periodTicks()) % size));
            case "corners" -> corners(samples);
            case "pulse" -> phase * 2 < emission.periodTicks() ? samples : List.of();
            case "twinkle" -> twinkle(samples, emission.seed(), tick);
            default -> samples;
        };
    }

    private static List<Vector> corners(List<Vector> samples) {
        if (samples.size() <= 4) {
            return samples;
        }
        int last = samples.size() - 1;
        return List.of(samples.get(0), samples.get(last / 3), samples.get(last * 2 / 3), samples.get(last));
    }

    private static List<Vector> twinkle(List<Vector> samples, long seed, long tick) {
        int count = Math.max(1, samples.size() / 8);
        ArrayList<Vector> selected = new ArrayList<>(count);
        long state = seed ^ tick * 0x9E3779B97F4A7C15L;
        for (int index = 0; index < count; index++) {
            state ^= state >>> 12;
            state ^= state << 25;
            state ^= state >>> 27;
            selected.add(samples.get((int) Math.floorMod(state, samples.size())));
        }
        return List.copyOf(selected);
    }
}
