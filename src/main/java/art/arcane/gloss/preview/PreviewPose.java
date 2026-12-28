package art.arcane.gloss.preview;

import org.bukkit.Location;
import org.bukkit.util.Vector;

/** Where a card hangs for one eye: the plane in front of the target, its axes and its scale there. */
record PreviewPose(Location eye, Location anchor, Vector right, Vector up, double scale) {
  private static final int LAYOUT_PIXELS_PER_BLOCK = 160;
  private static final double COMFORT_DISTANCE = 1.5;
  private static final double HALF_BLOCK = 0.5;
  private static final double EDGE_MARGIN = 0.12;
  private static final double MIN_DISTANCE = 0.12;
  private static final double MIN_SCALE_FACTOR = 0.08;
  private static final double DEPTH_FRACTION_PER_UNIT = 0.04;
  private static final double MIN_DEPTH_SHRINK = 0.5;

  /**
   * How far the eye may drift from the pose the card was placed at before it is placed again. A
   * card anchored to the eye moves with every mouse sample, and a sub-centimetre shift is not a
   * pixel on screen — it is only packets.
   */
  private static final double TRANSLATION_DEADBAND = 0.02;
  private static final double TRANSLATION_DEADBAND_SQUARED = TRANSLATION_DEADBAND * TRANSLATION_DEADBAND;
  private static final float ROTATION_DEADBAND_DEGREES = 0.5F;

  static PreviewPose of(Location eye, Vector targetCenter, double documentScale, float viewerScale) {
    Vector look = eye.getDirection();
    if (look.lengthSquared() <= 1.0E-6) {
      look = new Vector(0, 0, 1);
    }
    look.normalize();
    Vector worldUp = new Vector(0, 1, 0);
    Vector right = look.clone().crossProduct(worldUp);
    if (right.lengthSquared() <= 1.0E-6) {
      double yaw = Math.toRadians(eye.getYaw());
      right = new Vector(Math.cos(yaw), 0, Math.sin(yaw));
    }
    right.normalize();
    Vector up = right.clone().crossProduct(look);
    if (up.lengthSquared() <= 1.0E-6) {
      up = worldUp;
    }
    up.normalize();

    double distanceToTarget = eye.toVector().distance(targetCenter);
    double surfaceDistance = Math.max(0.0, distanceToTarget - HALF_BLOCK);
    double anchorDistance = Math.max(MIN_DISTANCE, Math.min(COMFORT_DISTANCE, surfaceDistance - EDGE_MARGIN));
    double distanceFactor = Math.max(MIN_SCALE_FACTOR, Math.min(1.0, anchorDistance / COMFORT_DISTANCE));
    Location anchor = eye.clone().add(look.clone().multiply(anchorDistance));
    anchor.setYaw(0F);
    anchor.setPitch(0F);
    return new PreviewPose(eye, anchor, right, up, documentScale * viewerScale * distanceFactor);
  }

  /** Blocks of one layout pixel on a card of this scale. */
  static double pixel(double scale) {
    return scale / LAYOUT_PIXELS_PER_BLOCK;
  }

  /**
   * Layout pixel to world position. Written out in components rather than through {@code Vector}
   * temporaries — the reposition pass runs this three times per element per tick — but the
   * arithmetic and its evaluation order are the ones the vector form produced, so the coordinates
   * are bit-identical.
   */
  Location at(double pxX, double pxY, double pxZ, double unit) {
    double acrossX = pxX * unit;
    double acrossY = pxY * unit;
    double planeX = anchor.getX() + right.getX() * acrossX + up.getX() * acrossY;
    double planeY = anchor.getY() + right.getY() * acrossX + up.getY() * acrossY;
    double planeZ = anchor.getZ() + right.getZ() * acrossX + up.getZ() * acrossY;
    double shrink = depthShrink(pxZ);
    Location projected = eye.clone();
    projected.setX(eye.getX() + (planeX - eye.getX()) * shrink);
    projected.setY(eye.getY() + (planeY - eye.getY()) * shrink);
    projected.setZ(eye.getZ() + (planeZ - eye.getZ()) * shrink);
    projected.setYaw(eye.getYaw() - 180F);
    projected.setPitch(-eye.getPitch());
    return projected;
  }

  static double depthShrink(double z) {
    return Math.max(MIN_DEPTH_SHRINK, 1.0 - z * DEPTH_FRACTION_PER_UNIT);
  }

  boolean movedFrom(PreviewPose placed) {
    double dx = eye.getX() - placed.eye.getX();
    double dy = eye.getY() - placed.eye.getY();
    double dz = eye.getZ() - placed.eye.getZ();
    return dx * dx + dy * dy + dz * dz >= TRANSLATION_DEADBAND_SQUARED
        || Math.abs(yawDelta(eye.getYaw(), placed.eye.getYaw())) >= ROTATION_DEADBAND_DEGREES
        || Math.abs(eye.getPitch() - placed.eye.getPitch()) >= ROTATION_DEADBAND_DEGREES;
  }

  /** Signed shortest turn between two yaws, so 359.9 to 0.1 reads as a fifth of a degree. */
  private static float yawDelta(float yaw, float previous) {
    float delta = (yaw - previous) % 360F;
    if (delta > 180F) {
      return delta - 360F;
    }
    if (delta < -180F) {
      return delta + 360F;
    }
    return delta;
  }
}
