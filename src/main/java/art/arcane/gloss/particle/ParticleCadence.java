package art.arcane.gloss.particle;

import art.arcane.gloss.api.ParticleLayer;

import java.util.LinkedHashMap;

/** When each layer of one source last emitted for one viewer. */
final class ParticleCadence {
    private final LinkedHashMap<String, Long> emittedTicks = new LinkedHashMap<>(8, 0.75F, true);

    boolean isDue(ParticleLayer layer, long tick) {
        Long previous = emittedTicks.get(layer.id());
        return previous == null || tick < previous || tick - previous >= layer.emission().intervalTicks();
    }

    void emitted(ParticleLayer layer, long tick) {
        emittedTicks.put(layer.id(), tick);
        if (emittedTicks.size() > ParticleLayer.MAX_LAYERS) {
            emittedTicks.pollFirstEntry();
        }
    }
}
