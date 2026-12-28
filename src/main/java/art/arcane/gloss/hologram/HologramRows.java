package art.arcane.gloss.hologram;

import java.util.ArrayList;
import java.util.List;

/** Where each authored line of a hologram sits above its origin, bottom row at zero. */
record HologramRows(HologramLine line, double height, double centerY) {
    static List<HologramRows> of(List<HologramLine> lines, float textScaleY) {
        int totalRows = 0;
        for (HologramLine line : lines) {
            totalRows += HologramLineRenderer.rows(line, textScaleY);
        }
        double rowHeight = HologramLineRenderer.TEXT_ROW_HEIGHT * textScaleY;
        double offset = rowHeight * totalRows;
        List<HologramRows> placed = new ArrayList<>(lines.size());
        for (HologramLine line : lines) {
            double height = HologramLineRenderer.rows(line, textScaleY) * rowHeight;
            offset -= height / 2.0D;
            placed.add(new HologramRows(line, height, offset));
            offset -= height / 2.0D;
        }
        return List.copyOf(placed);
    }
}
