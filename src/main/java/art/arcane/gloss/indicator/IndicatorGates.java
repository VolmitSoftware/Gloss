package art.arcane.gloss.indicator;

import art.arcane.gloss.service.AdmissionBudget;
import art.arcane.volmlib.util.scheduling.SlidingWindowRateLimiter;

import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

/** The limits a hit passes before it becomes a number, in the order they are asked. */
final class IndicatorGates {
    private static final long WINDOW_MS = 1000L;

    private final Map<UUID, Long> debounce = new ConcurrentHashMap<>();
    private final IndicatorSampleWindow samples = new IndicatorSampleWindow();
    private final IndicatorBudget budget = new IndicatorBudget(WINDOW_MS);
    private final AdmissionBudget live = new AdmissionBudget(Integer.MAX_VALUE);
    private final SlidingWindowRateLimiter rateLimiter;

    IndicatorGates(SlidingWindowRateLimiter rateLimiter) {
        this.rateLimiter = rateLimiter;
    }

    /** Null while a sample of this entity is open: that one shows this hit too. */
    AdmissionBudget.Lease begin(UUID entity, DamageIndicatorSettingsDoc.Limits limits) {
        return samples.begin(entity, limits.maxPendingSamples());
    }

    boolean finish(UUID entity, AdmissionBudget.Lease sample) {
        return samples.finish(entity, sample);
    }

    boolean admits(UUID entity, int maxPerSecond, long debounceMs, long nowMs) {
        return !budget.saturated(nowMs, maxPerSecond) && claimDebounce(debounce, entity, nowMs, debounceMs);
    }

    static double amount(boolean damage, double before, double after) {
        return damage ? before - after : after - before;
    }

    static boolean counts(double amount, DamageIndicatorSettingsDoc.Limits limits) {
        return amount > limits.minimumDelta();
    }

    boolean passes(int maxPerSecond, long nowMs) {
        if (!rateLimiter.tryAcquire(maxPerSecond)) {
            return false;
        }
        budget.record(nowMs, maxPerSecond);
        return true;
    }

    AdmissionBudget.Lease show(DamageIndicatorSettingsDoc.Limits limits, int maxActive) {
        return live.tryAcquire(liveLimit(limits.maxPerSecond(), limits.lifetimeMs(), maxActive));
    }

    int active() {
        return live.active();
    }

    void expireDebounce(long nowMs) {
        debounce.values().removeIf(until -> until <= nowMs);
    }

    void clearSamples() {
        samples.clear();
    }

    void clearDebounce() {
        debounce.clear();
    }

    static boolean claimDebounce(Map<UUID, Long> debounce, UUID entityId, long nowMs, long windowMs) {
        Long existing = debounce.putIfAbsent(entityId, nowMs + windowMs);
        if (existing == null) {
            return true;
        }
        if (existing > nowMs) {
            return false;
        }
        return debounce.replace(entityId, existing, nowMs + windowMs);
    }

    static int liveLimit(int maxPerSecond, long maxMsAlive, int maximum) {
        long rate = Math.max(1L, maxPerSecond);
        long lifetime = Math.max(1L, maxMsAlive);
        int limit = Math.max(1, maximum);
        if (lifetime > (limit * 1000L) / rate) {
            return limit;
        }
        long expected = (rate * lifetime + 999L) / 1000L;
        return (int) Math.min(limit, Math.max(1L, expected));
    }
}
