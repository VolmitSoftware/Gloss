package art.arcane.gloss.drop;

import org.bukkit.util.Vector;

record RealDropAnimationInput(
    int deltaTicks,
    boolean supported,
    boolean submerged,
    boolean inLava,
    boolean bounced,
    double deltaX,
    double deltaZ,
    double velocityX,
    double velocityY,
    double velocityZ,
    double impactSpeed
) {
    RealDropAnimationInput {
        deltaTicks = Math.max(1, deltaTicks);
        impactSpeed = Math.max(0.0D, impactSpeed);
    }

    /** {@code wasSupported} and {@code lastVelocityY} are what the poll before saw. */
    static RealDropAnimationInput of(int deltaTicks, boolean onGround, boolean wasSupported, boolean submerged, boolean inLava,
                                     boolean bounced, double movedX, double movedZ, Vector velocity, double lastVelocityY) {
        return new RealDropAnimationInput(deltaTicks, onGround && !bounced, submerged, inLava, bounced,
            wasSupported ? movedX : 0.0D, wasSupported ? movedZ : 0.0D,
            velocity.getX(), velocity.getY(), velocity.getZ(),
            onGround && !wasSupported ? Math.max(0.0D, -lastVelocityY) : 0.0D);
    }

    double horizontalSpeedSquared() {
        return velocityX * velocityX + velocityZ * velocityZ;
    }

    double speed() {
        return Math.sqrt(horizontalSpeedSquared() + velocityY * velocityY);
    }
}
