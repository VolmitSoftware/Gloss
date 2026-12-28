/// The button under a list, by itself and as what opens a menu.
library;

import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:gloss_editor/property/add_button.dart';
import 'package:test/test.dart';

void main() {
  test('opens a menu without a second button in it', () {
    final PageDriver page = PageDriver(
      ArcaneDropdownMenu(
        trigger: const AddButton('Add action', null),
        items: <ArcaneMenuItem>[
          MenuItemAction(label: 'Message', onSelect: () {}),
        ],
      ),
    );
    addTearDown(page.dispose);
    page.pump();
    expect(
      'button "Add action"'.allMatches(page.outline),
      hasLength(1),
      reason: page.outline,
    );
    expect(page.outline, isNot(contains('(disabled)')));
  });
}
