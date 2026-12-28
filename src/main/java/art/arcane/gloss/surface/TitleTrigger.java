package art.arcane.gloss.surface;

import java.util.HashSet;
import java.util.Set;

/** When one viewer's automatic title is shown again: once, on every new look, or on a repeat interval. */
final class TitleTrigger {
    private final Set<String> firedOnce = new HashSet<>();
    private String lastKey;
    private long lastTick;

    boolean arm(String surfaceId, String profileId, String trigger, int repeatTicks, long nowTicks) {
        String key = surfaceId + "/" + profileId;
        if ("once".equals(trigger)) {
            if (!firedOnce.add(surfaceId)) {
                return false;
            }
            lastKey = key;
            lastTick = nowTicks;
            return true;
        }
        if (!key.equals(lastKey)) {
            lastKey = key;
            lastTick = nowTicks;
            return true;
        }
        if ("repeat".equals(trigger) && nowTicks - lastTick >= repeatTicks) {
            lastTick = nowTicks;
            return true;
        }
        return false;
    }

    void forget() {
        lastKey = null;
    }
}
