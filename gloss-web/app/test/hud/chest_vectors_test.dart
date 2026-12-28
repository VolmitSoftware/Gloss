/// The chest against the results of the plugin's own classes.
library;

import 'package:gloss_editor/kinds/inventory/chest_pages.dart';
import 'package:gloss_editor/kinds/inventory/chest_toggles.dart';
import 'package:gloss_editor/kinds/inventory/chest_window.dart';
import 'package:gloss_editor/model/gloss_inventory.dart';
import 'package:test/test.dart';

import '../vectors/cases.dart';

void main() {
  vectors('inventory-pages', (VectorCase row) {
    final int entries = whole(row['entries']), size = whole(row['pageSize']);
    final int page = whole(row['page']);
    expect(ChestPages.count(entries, size), row['pages']);
    expect(
      ChestPages.target(row['target'] as String?, page, entries, size),
      row['next'],
    );
    expect(
      ChestPages.of(
        List<int>.generate(entries, (int at) => at),
        whole(row['next']),
        size,
      ),
      row['shown'],
    );
  });

  vectors('inventory-toggle', (VectorCase row) {
    final ChestToggles toggles = ChestToggles();
    for (final VectorCase step in rowsOf(row['steps'])) {
      final int slot = whole(step['slot']);
      final bool listed = step['listed']! as bool;
      switch (step['move']) {
        case 'resolve':
          toggles.resolve(
            slot,
            step['binding'],
            listed: listed,
            changes: step['dynamic']! as bool,
            starts: () => step['initial']! as bool,
          );
        case 'flip':
          toggles.flip(slot, listed: listed);
        case 'clear':
          toggles.clear();
      }
      expect(toggles.isOn(slot, listed: listed), step['value']);
    }
  });

  vectors('inventory-mask', (VectorCase row) {
    final GlossInventoryDoc document = GlossInventoryDoc.fromJson(
      row['document'],
    );
    final Map<String, Object?> items = <String, Object?>{
      for (final ChestSlot slot in ChestWindow(document).slots)
        if (slot.part != listPart && slot.body.isNotEmpty)
          '${slot.index}': (slot.body['icon']! as Map<String, Object?>)['item'],
    };
    // The list lies over what the mask and the slots have there.
    final List<Object?> cells = row['list']! as List<Object?>;
    expect(items, <String, Object?>{
      for (final MapEntry<String, Object?> slot in objectOf(
        row['slots'],
      ).entries)
        if (int.parse(slot.key) != cells.first) slot.key: slot.value,
    });
    expect(ChestWindow(document).cells, cells);
  });
}
