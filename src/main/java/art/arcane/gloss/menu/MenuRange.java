package art.arcane.gloss.menu;

import art.arcane.gloss.config.MenuDefinitionData;
import org.bukkit.util.Vector;

/** How far a viewer may walk from an open menu before it closes. */
record MenuRange(double maxDistance, double offsetLengthSquared) {
  static MenuRange of(MenuDefinitionData menu) {
    return new MenuRange(menu.getMaxDistance(), menu.getOffset().lengthSquared());
  }

  boolean holds(Vector centre, Vector feet) {
    return centre.distanceSquared(feet) <= maxDistance * maxDistance + offsetLengthSquared;
  }
}
