package art.arcane.gloss.drop;

import art.arcane.gloss.GlossConfig;
import org.bukkit.util.Vector;

/** What a style's {@code physics} does to a dropped item's speed between two polls. */
final class DropPhysics {
    private static final double VANILLA_ITEM_GRAVITY = 0.04D;
    private static final double WATER_BUOYANCY_STEP = 0.02D;
    private static final double BOUNCE_MIN_APPROACH = 0.08D;
    private static final double REBOUND_SPEED = 0.02D;

    private DropPhysics() {
    }

    record Step(Vector velocity, boolean changed, boolean bounced) {
    }

    static boolean floating(GlossConfig.RealDrops.Physics physics) {
        return physics.gravityMultiplier() <= 0.0F;
    }

    static Step step(Vector velocity, GlossConfig.RealDrops.Physics physics, boolean onGround,
                     boolean previouslyOnGround, double lastVelocityY, boolean inWater, int elapsedTicks) {
        int intervalTicks = Math.max(1, elapsedTicks);
        double x = velocity.getX();
        double y = velocity.getY();
        double z = velocity.getZ();
        boolean floating = floating(physics);
        boolean changed = false;
        boolean bounced = false;

        if (floating && y != 0.0D) {
            y = 0.0D;
            changed = true;
        }
        if (!floating && physics.gravityMultiplier() != 1.0F && !onGround) {
            y -= VANILLA_ITEM_GRAVITY * (physics.gravityMultiplier() - 1.0F) * intervalTicks;
            changed = true;
        }
        if (inWater && physics.waterBuoyancy() > 0.0F) {
            y += WATER_BUOYANCY_STEP * physics.waterBuoyancy() * intervalTicks;
            changed = true;
        }
        if (inWater && physics.waterDrag() > 0.0F) {
            double retained = Math.pow(1.0D - physics.waterDrag(), intervalTicks);
            x *= retained;
            y *= retained;
            z *= retained;
            changed = true;
        }
        if (physics.bounce() > 0.0F && onGround && !previouslyOnGround
            && lastVelocityY < -BOUNCE_MIN_APPROACH) {
            y = -lastVelocityY * physics.bounce();
            bounced = true;
            changed = true;
        }
        return new Step(changed ? new Vector(x, y, z) : velocity, changed, bounced);
    }

    /** An item that turned upward in the air between two polls, off a slime block or an explosion. */
    static boolean rebounded(boolean onGround, double lastVelocityY, double velocityY) {
        return !onGround && lastVelocityY < -REBOUND_SPEED && velocityY > REBOUND_SPEED;
    }
}
