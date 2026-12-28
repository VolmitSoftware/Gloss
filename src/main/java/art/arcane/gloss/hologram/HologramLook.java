package art.arcane.gloss.hologram;

import art.arcane.gloss.condition.ShowCondition;

import java.util.List;
import java.util.function.Predicate;

/** A look of a hologram with its compiled condition. */
record HologramLook(HologramDoc.Variant variant, ShowCondition condition) {
    static List<HologramLook> of(List<HologramDoc.Variant> variants) {
        return variants.stream().map(variant -> new HologramLook(variant, ShowCondition.of(variant.when()))).toList();
    }

    /** The first look that holds, null for the hologram itself. */
    static HologramDoc.Variant select(List<HologramLook> looks, Predicate<ShowCondition> holds) {
        for (HologramLook look : looks) {
            if (holds.test(look.condition())) {
                return look.variant();
            }
        }
        return null;
    }
}
