package art.arcane.gloss.hologram;

import art.arcane.gloss.api.ParticleLayer;
import art.arcane.gloss.entity.EntityOverlayDoc;
import art.arcane.gloss.particle.ParticleFrame;
import art.arcane.gloss.particle.ParticleService;
import org.bukkit.Color;
import org.bukkit.Location;
import org.bukkit.Particle;
import org.bukkit.util.Vector;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.io.File;
import java.lang.reflect.Constructor;
import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.function.Function;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

class ParticleEmissionCadenceTest {
    @TempDir
    File dataFolder;

    @Test
    void skippedClockSlotsDoNotStarveTheSteadyFrame() throws Exception {
        try (Fixture fixture = new Fixture(dataFolder)) {
            Object source = new Object();
            ParticleLayer layer = layer("frame", 4);
            List<Long> emittedTicks = new ArrayList<>();
            for (long tick = 1L; tick <= 21L; tick += 2L) {
                int previous = fixture.viewer.particleLocations.size();
                fixture.emit(source, layer, tick);
                if (fixture.viewer.particleLocations.size() > previous) {
                    emittedTicks.add(tick);
                }
            }
            assertEquals(List.of(1L, 5L, 9L, 13L, 17L, 21L), emittedTicks);
        }
    }

    @Test
    void missedIntervalsResumeOnceWithoutACatchUpBurst() throws Exception {
        try (Fixture fixture = new Fixture(dataFolder)) {
            Object source = new Object();
            ParticleLayer layer = layer("frame", 4);
            fixture.emit(source, layer, 1L);
            fixture.emit(source, layer, 101L);
            fixture.emit(source, layer, 101L);

            assertEquals(2, fixture.viewer.particleLocations.size());
            assertFalse(fixture.service.isDue(fixture.viewer.proxy, source, layer, 104L));
            assertTrue(fixture.service.isDue(fixture.viewer.proxy, source, layer, 105L));
        }
    }

    @Test
    void sourcesComponentsLayersAndViewersKeepIndependentCadence() throws Exception {
        try (Fixture fixture = new Fixture(dataFolder)) {
            Object first = new Object();
            Object second = new Object();
            ParticleLayer frame = layer("frame", 4);
            ParticleLayer accent = layer("accent", 4);
            fixture.emit(first, frame, 1L);
            fixture.emit(second, frame, 1L);
            fixture.emit(first, accent, 1L);
            fixture.emit(first, frame, 1L);

            CharacterizationHarness.PlayerHandle other = fixture.harness.join("Other", fixture.world, 0, 64, 0);
            fixture.service.emit(other.proxy, first, fixture.frame, frame, List.of(), 1L);

            assertEquals(3, fixture.viewer.particleLocations.size());
            assertEquals(1, other.particleLocations.size());
        }
    }

    @Test
    void returningInRangeCanEmitWithoutWaitingForAnotherInterval() throws Exception {
        try (Fixture fixture = new Fixture(dataFolder)) {
            Object source = new Object();
            ParticleLayer layer = layer("frame", 4);
            fixture.viewer.location.setX(1000D);
            fixture.emit(source, layer, 1L);
            assertTrue(fixture.viewer.particleLocations.isEmpty());

            fixture.viewer.location.setX(0D);
            fixture.emit(source, layer, 2L);
            assertEquals(1, fixture.viewer.particleLocations.size());
        }
    }

    @Test
    void everyTickTrailsAndBackwardClockChangesKeepEmitting() throws Exception {
        try (Fixture fixture = new Fixture(dataFolder)) {
            Object source = new Object();
            ParticleLayer layer = layer("trail", 1);
            fixture.emit(source, layer, 100L);
            fixture.emit(source, layer, 101L);
            fixture.emit(source, layer, 102L);
            fixture.emit(source, layer, 1L);
            fixture.emit(source, layer, 1L);
            assertEquals(4, fixture.viewer.particleLocations.size());
        }
    }

    @Test
    void quittingOrClearingTheServiceDiscardsCadence() throws Exception {
        try (Fixture fixture = new Fixture(dataFolder)) {
            Object source = new Object();
            ParticleLayer layer = layer("frame", 200);
            fixture.emit(source, layer, 1L);
            assertFalse(fixture.service.isDue(fixture.viewer.proxy, source, layer, 2L));

            fixture.service.prune(fixture.viewer.uuid);
            fixture.emit(source, layer, 2L);
            assertEquals(2, fixture.viewer.particleLocations.size());

            fixture.service.clear();
            assertTrue(fixture.service.isDue(fixture.viewer.proxy, source, layer, 3L));
        }
    }

    @Test
    void geometryParticlesHaveNoAddedSpreadOrLaunchSpeed() throws Exception {
        try (Fixture fixture = new Fixture(dataFolder)) {
            fixture.emit(new Object(), layer("frame", 4), 1L);
            List<Object> call = fixture.viewer.particleCalls.getFirst();
            assertEquals(8, call.size());
            assertEquals(1, call.get(2));
            for (int index = 3; index <= 6; index++) {
                assertEquals(0.0D, call.get(index));
            }
            assertNull(call.get(7));
        }
    }

    @Test
    void trailParticlesTravelAlongTheFrameAxes() throws Exception {
        try (Fixture fixture = new Fixture(dataFolder)) {
            ParticleLayer layer = trailLayer("");
            fixture.prime(layer, Particle.TRAIL, Color.RED);
            ParticleFrame turned = new ParticleFrame(fixture.harness.at(fixture.world, 0D, 65D, 2D),
                new Vector(0D, 0D, 1D), new Vector(0D, 1D, 0D), new Vector(-1D, 0D, 0D));
            fixture.service.emit(fixture.viewer.proxy, new Object(), turned, layer, List.of(), 1L);

            List<Object> call = fixture.viewer.particleCalls.getFirst();
            Vector start = ((Location) call.get(1)).toVector();
            Particle.Trail trail = (Particle.Trail) call.get(7);
            assertEquals(Color.RED, trail.getColor());
            assertEquals(40, trail.getDuration());
            assertEquals(new Vector(0D, -2D, 1D), trail.getTarget().toVector().subtract(start));
        }
    }

    @Test
    void spreadTrailParticlesKeepTheirOwnTargets() throws Exception {
        try (Fixture fixture = new Fixture(dataFolder)) {
            ParticleLayer layer = trailLayer(",\"count\":4,\"spread\":[0.5,0.5,0.5]");
            fixture.prime(layer, Particle.TRAIL, Color.RED);
            fixture.emit(new Object(), layer, 1L);

            assertEquals(4, fixture.viewer.particleCalls.size());
            assertEquals(4, new HashSet<>(fixture.viewer.particleLocations).size());
            for (List<Object> call : fixture.viewer.particleCalls) {
                assertEquals(1, call.get(2));
                assertEquals(0.0D, call.get(3));
                Particle.Trail trail = (Particle.Trail) call.get(7);
                Vector moved = trail.getTarget().toVector().subtract(((Location) call.get(1)).toVector());
                assertEquals(0.0D, moved.distance(new Vector(1D, -2D, 0D)), 1.0E-9D);
            }
        }
    }

    private static ParticleLayer trailLayer(String extra) {
        return EntityOverlayDoc.parse("particles.json", """
            {"schemaVersion":2,"revision":1,"particleLayers":[{
              "id":"sparks","target":{"scope":"local"},"geometry":{"type":"point"},
              "particle":{"key":"minecraft:trail","color":"#ff0000","travel":[1,-2,0],"durationTicks":40%s},
              "emission":{"intervalTicks":4,"pattern":"steady"}}]}
            """.formatted(extra)).particleLayers().getFirst();
    }

    private static ParticleLayer layer(String id, int intervalTicks) {
        return EntityOverlayDoc.parse("particles.json", """
            {"schemaVersion":2,"revision":1,"particleLayers":[{
              "id":"%s","target":{"scope":"local"},"geometry":{"type":"point"},
              "particle":{"key":"minecraft:end_rod"},
              "emission":{"intervalTicks":%d,"pattern":"steady"}}]}
            """.formatted(id, intervalTicks)).particleLayers().getFirst();
    }

    private static final class Fixture implements AutoCloseable {
        private final CharacterizationHarness harness;
        private final CharacterizationHarness.WorldState world;
        private final CharacterizationHarness.PlayerHandle viewer;
        private final ParticleService service;
        private final ParticleFrame frame;

        private Fixture(File folder) throws Exception {
            harness = new CharacterizationHarness(folder);
            world = harness.world("world");
            viewer = harness.join("Viewer", world, 0, 64, 0);
            service = harness.gloss.runtime().particles();
            frame = new ParticleFrame(harness.at(world, 0D, 65D, 2D),
                new Vector(1D, 0D, 0D), new Vector(0D, 1D, 0D), new Vector(0D, 0D, 1D));
            prime(layer("frame", 4), Particle.END_ROD, null);
        }

        private void prime(ParticleLayer layer, Particle particle, Object data) throws Exception {
            Class<?> resolvedClass = Class.forName("art.arcane.gloss.particle.ParticleService$ResolvedParticle");
            Constructor<?> constructor = resolvedClass.getDeclaredConstructor(Particle.class, Object.class);
            constructor.setAccessible(true);
            Field particles = ParticleService.class.getDeclaredField("particles");
            particles.setAccessible(true);
            Object cache = particles.get(service);
            Method get = cache.getClass().getDeclaredMethod("get", Object.class, Function.class);
            get.setAccessible(true);
            Object resolved = constructor.newInstance(particle, data);
            Function<ParticleLayer.ParticleSpec, Object> factory = ignored -> resolved;
            assertEquals(resolved, get.invoke(cache, layer.particle(), factory));
        }

        private void emit(Object source, ParticleLayer layer, long tick) {
            service.emit(viewer.proxy, source, frame, layer, List.of(), tick);
        }

        @Override
        public void close() {
            harness.close();
        }
    }
}
