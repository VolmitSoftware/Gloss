package art.arcane.gloss.waypoint;

import art.arcane.gloss.api.WaypointSpec;

import java.util.Objects;

/**
 * What one viewer should be tracking for one waypoint right now. {@code azimuthRadians} is null
 * while the exact position is sent and set once the waypoint is past its range, where the client
 * only learns a bearing.
 */
public record WaypointTarget(String id, int color, WaypointStyle style, double x, double y, double z,
                             Float azimuthRadians, String styleKey) {
    public WaypointTarget(String id, int color, WaypointStyle style, double x, double y, double z,
                          Float azimuthRadians) {
        this(id, color, style, x, y, z, azimuthRadians,
            (style == null ? WaypointStyle.DEFAULT : style).serializedName());
    }

    public WaypointTarget {
        id = Objects.requireNonNull(id, "waypoint id");
        color = color & 0xFFFFFF;
        style = style == null ? WaypointStyle.DEFAULT : style;
        styleKey = new WaypointStyleKey(styleKey).resourceKey();
    }

    /** The anchor as one eye sees it; a range above zero sends only the bearing beyond it. */
    static WaypointTarget seen(WaypointSpec spec, double x, double y, double z, double eyeX, double eyeY,
                               double eyeZ, String styleKey) {
        double dx = x - eyeX;
        double dy = y - eyeY;
        double dz = z - eyeZ;
        double distance = Math.sqrt(dx * dx + dy * dy + dz * dz);
        Float azimuth = spec.range() > 0.0D && distance > spec.range() ? (float) Math.atan2(dx, dz) : null;
        return new WaypointTarget(spec.id(), spec.color(), WaypointStyle.DEFAULT, x, y, z, azimuth, styleKey);
    }

    public boolean azimuth() {
        return azimuthRadians != null;
    }

    public double distanceTo(double otherX, double otherY, double otherZ) {
        double dx = x - otherX;
        double dy = y - otherY;
        double dz = z - otherZ;
        return Math.sqrt(dx * dx + dy * dy + dz * dz);
    }
}
