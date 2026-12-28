package art.arcane.gloss.tab;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/** Who a tab list section shows, in which cell, and how many its last cell counts instead. */
record TablistSectionFill<T>(List<TablistSectionFill.Listed<T>> shown, int hidden) {
    record Listed<T>(T value, String name, UUID id, int order, List<Object> keys) {
    }

    static <T> TablistSectionFill<T> of(List<Listed<T>> players, List<TablistLayoutRuntime.SortKey> sort,
                                        int capacity, boolean countsOverflow) {
        List<Listed<T>> listed = new ArrayList<>(players);
        listed.sort((left, right) -> compare(left, right, sort));
        int shown = countsOverflow && listed.size() > capacity ? capacity - 1 : Math.min(capacity, listed.size());
        return new TablistSectionFill<>(List.copyOf(listed.subList(0, shown)),
            countsOverflow && listed.size() > capacity ? listed.size() - shown : 0);
    }

    private static int compare(Listed<?> left, Listed<?> right, List<TablistLayoutRuntime.SortKey> keys) {
        for (int index = 0; index < keys.size(); index++) {
            TablistLayoutRuntime.SortKey key = keys.get(index);
            int compared = key.number() ? Double.compare((Double) left.keys().get(index), (Double) right.keys().get(index))
                : ((String) left.keys().get(index)).compareTo((String) right.keys().get(index));
            if (compared != 0) {
                return key.descending() ? -compared : compared;
            }
        }
        int order = keys.isEmpty() ? Integer.compare(right.order(), left.order()) : 0;
        if (order != 0) {
            return order;
        }
        int name = String.CASE_INSENSITIVE_ORDER.compare(left.name(), right.name());
        return name == 0 ? left.id().compareTo(right.id()) : name;
    }
}
