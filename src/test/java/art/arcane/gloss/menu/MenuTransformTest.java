package art.arcane.gloss.menu;

import art.arcane.gloss.util.common.math.CollisionPlane;
import org.bukkit.Location;
import org.bukkit.util.Vector;
import org.joml.Quaternionf;
import org.joml.Vector3f;
import org.junit.Test;

import static org.junit.Assert.assertEquals;

public class MenuTransformTest {

  @Test
  public void renderBlockOrbitAndHitboxShareOneYawAndScale() {
    MenuTransform transform = new MenuTransform(
        new Location(null, 10D, 64D, 20D),
        new Vector(0D, 1D, 2D),
        90F,
        0F,
        0F,
        2F
    );
    Location component = transform.componentPosition(new Vector(1D, 0.5D, 0.25D));
    Location block = transform.localPosition(component, new Vector(0D, -0.95D, 0.3D));
    CollisionPlane plane = transform.createPlane(component.toVector(), 2F, 1F);
    Vector expectedNormal = transform.localVector(new Vector(0D, 0D, -1D)).normalize();
    Vector expectedBlockOffset = transform.localVector(new Vector(0D, -0.95D, 0.3D));

    assertEquals(270F, component.getYaw(), 0F);
    assertVector(expectedNormal, plane.getNormal());
    assertVector(expectedBlockOffset, block.toVector().subtract(component.toVector()));
  }

  @Test(expected = IllegalArgumentException.class)
  public void rejectsNonPositiveScale() {
    new MenuTransform(new Location(null, 0D, 0D, 0D), new Vector(), 0F, 0F, 0F, 0F);
  }

  @Test
  public void pitchAndRollRotateLayoutAndHitboxTogether() {
    MenuTransform transform = new MenuTransform(
        new Location(null, 4D, 8D, 12D),
        new Vector(),
        35F,
        25F,
        -15F,
        1.5F
    );
    Vector center = transform.componentPosition(new Vector(0.5D, 0.75D, 0.25D)).toVector();
    CollisionPlane plane = transform.createPlane(center, 2F, 1F);
    Vector expectedNormal = transform.localVector(new Vector(0D, 0D, -1D)).normalize();
    Vector expectedUp = transform.localVector(new Vector(0D, 1D, 0D)).normalize();

    assertVector(expectedNormal, plane.getNormal());
    assertVector(expectedUp, plane.getUp());
    assertEquals(25F, transform.pitch(), 0F);
    assertEquals(-15F, transform.roll(), 0F);
  }

  @Test
  public void aTiltedDisplayFacesAndLeansTheSameWayAsItsHitbox() {
    for (float pitch : new float[]{0F, 25F, -40F}) {
      for (float roll : new float[]{0F, 72F, -144F}) {
        MenuTransform transform = new MenuTransform(
            new Location(null, 4D, 8D, 12D), new Vector(), 35F, pitch, roll, 1F);
        CollisionPlane plane = transform.createPlane(new Vector(), 1F, 1F);
        Location oriented = transform.componentPosition(new Vector());
        Quaternionf display = clientRotation(oriented.getYaw(), oriented.getPitch(), transform.displayRoll());

        assertAxis(plane.getNormal(), display.transform(new Vector3f(0F, 0F, 1F)));
        assertAxis(plane.getUp(), display.transform(new Vector3f(0F, 1F, 0F)));
      }
    }
  }

  @Test
  public void anUntiltedPanelKeepsPositiveZeroAngles() {
    MenuTransform transform = new MenuTransform(
        new Location(null, 0D, 0D, 0D), new Vector(), 0F, 0F, 0F, 1F);

    assertEquals(0, Float.compare(0F, transform.displayPitch()));
    assertEquals(0, Float.compare(0F, transform.displayRoll()));
  }

  private static Quaternionf clientRotation(float yaw, float pitch, float roll) {
    return new Quaternionf()
        .rotationYXZ((float) Math.toRadians(-yaw), (float) Math.toRadians(pitch), 0F)
        .rotateZ((float) Math.toRadians(roll));
  }

  private static void assertAxis(Vector expected, Vector3f actual) {
    assertEquals(expected.getX(), actual.x, 0.00001D);
    assertEquals(expected.getY(), actual.y, 0.00001D);
    assertEquals(expected.getZ(), actual.z, 0.00001D);
  }

  private static void assertVector(Vector expected, Vector actual) {
    assertEquals(expected.getX(), actual.getX(), 0.000001D);
    assertEquals(expected.getY(), actual.getY(), 0.000001D);
    assertEquals(expected.getZ(), actual.getZ(), 0.000001D);
  }
}
