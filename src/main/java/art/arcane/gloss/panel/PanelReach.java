package art.arcane.gloss.panel;

/** Whether a panel is close enough to be drawn for a viewer, or to be pressed by one. */
final class PanelReach {
  private PanelReach() {
  }

  static boolean within(double distanceSquared, double range) {
    return distanceSquared <= range * range;
  }
}
