package art.arcane.gloss;

import art.arcane.volmlib.integration.ReloadAware;
import art.arcane.volmlib.util.plugin.ComponentLog;
import io.github.slimjar.app.builder.SpigotApplicationBuilder;
import org.bukkit.plugin.java.JavaPlugin;

import java.util.concurrent.CompletionStage;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentMap;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicLong;
import java.util.logging.Level;
import java.util.logging.Logger;

/**
 * The plugin class. Services and lifecycle live in {@link GlossRuntime}: the packed jar keeps every class this one
 * names outside its compressed runtime, so this class stays small.
 */
public final class Gloss extends JavaPlugin implements ReloadAware {
    private static final long FAILURE_LOG_THROTTLE_NANOS = TimeUnit.MINUTES.toNanos(1L);
    private static final ConcurrentMap<String, FailureLogThrottle> FAILURE_LOG_THROTTLES = new ConcurrentHashMap<>();
    private static final Logger FALLBACK_LOGGER = Logger.getLogger("Gloss");
    private static final String LOG_DISCRIMINATOR = ComponentLog.discriminator("Gloss", "&#b47aff");

    public static Gloss instance;

    private final GlossRuntime runtime;

    public Gloss() {
        getLogger().info("Loading dependencies...");
        new SpigotApplicationBuilder(this).build();
        getLogger().info("Dependencies loaded.");
        runtime = new GlossRuntime(this);
    }

    public GlossRuntime runtime() {
        return runtime;
    }

    public static void info(String message, Object... args) {
        log(Level.INFO, message, args);
    }

    public static void warn(String message, Object... args) {
        log(Level.WARNING, message, args);
    }

    public static void verbose(String message, Object... args) {
        log(Level.FINE, message, args);
    }

    public static void warnThrottled(String key, String message, Object... args) {
        logThrottled(Level.WARNING, key, message, args);
    }

    public static void log(Level logLevel, String message, Object... args) {
        Logger current = logger();
        if (!current.isLoggable(logLevel)) {
            return;
        }
        ComponentLog.logLegacy(instance, FALLBACK_LOGGER, LOG_DISCRIMINATOR, logLevel,
            format(message, args), null);
    }

    public static void logThrottled(Level logLevel, String key, String message, Object... args) {
        Logger current = logger();
        if (!current.isLoggable(logLevel)) {
            return;
        }
        long suppressed = claimFailureLog(key);
        if (suppressed < 0L) {
            return;
        }
        ComponentLog.logLegacy(instance, FALLBACK_LOGGER, LOG_DISCRIMINATOR, logLevel,
            withSuppressed(format(message, args), suppressed), null);
    }

    public static void logException(boolean isSevere, Throwable failure, int indents) {
        StringBuilder format = new StringBuilder("%s%s");
        for (int i = 0; i < indents; i++) {
            format.insert(0, "\t");
        }
        log(isSevere ? Level.SEVERE : Level.WARNING,
            format.toString(), failure.getClass().getSimpleName(),
            failure.getMessage() != null ? " - " + failure.getMessage() : "");
    }

    public static void logExceptionStack(boolean isSevere, Throwable failure, String message, Object... args) {
        Level level = isSevere ? Level.SEVERE : Level.WARNING;
        Logger current = logger();
        if (!current.isLoggable(level)) {
            return;
        }
        ComponentLog.logLegacy(instance, FALLBACK_LOGGER, LOG_DISCRIMINATOR, level,
            format(message, args), failure);
    }

    public static void logExceptionStackThrottled(boolean isSevere, String key, Throwable failure,
                                                   String message, Object... args) {
        Level level = isSevere ? Level.SEVERE : Level.WARNING;
        Logger current = logger();
        if (!current.isLoggable(level)) {
            return;
        }
        long suppressed = claimFailureLog(key);
        if (suppressed < 0L) {
            return;
        }
        ComponentLog.logLegacy(instance, FALLBACK_LOGGER, LOG_DISCRIMINATOR, level,
            withSuppressed(format(message, args), suppressed), failure);
    }

    private static Logger logger() {
        Gloss current = instance;
        return current == null ? FALLBACK_LOGGER : current.getLogger();
    }

    private static String format(String message, Object... args) {
        return args.length > 0 ? String.format(message, args) : message;
    }

    private static long claimFailureLog(String key) {
        FailureLogThrottle throttle = FAILURE_LOG_THROTTLES.computeIfAbsent(key,
            ignored -> new FailureLogThrottle());
        return throttle.claim(System.nanoTime());
    }

    private static String withSuppressed(String message, long suppressed) {
        return suppressed > 0L ? message + " (" + suppressed + " similar failures suppressed.)" : message;
    }

    @Override
    public void onLoad() {
        instance = this;
        runtime.load();
    }

    @Override
    public void onEnable() {
        instance = this;
        runtime.enable();
    }

    @Override
    public void onDisable() {
        runtime.disable();
        instance = null;
    }

    @Override
    public CompletionStage<Void> commitReload(PreUnloadReason reason) {
        return runtime.commitReload(reason);
    }

    private static final class FailureLogThrottle {
        private final AtomicLong nextLogAtNanos = new AtomicLong(Long.MIN_VALUE);
        private final AtomicLong suppressed = new AtomicLong();

        private long claim(long nowNanos) {
            while (true) {
                long next = nextLogAtNanos.get();
                if (next != Long.MIN_VALUE && nowNanos - next < 0L) {
                    suppressed.incrementAndGet();
                    return -1L;
                }
                if (nextLogAtNanos.compareAndSet(next, nowNanos + FAILURE_LOG_THROTTLE_NANOS)) {
                    return suppressed.getAndSet(0L);
                }
            }
        }
    }
}
