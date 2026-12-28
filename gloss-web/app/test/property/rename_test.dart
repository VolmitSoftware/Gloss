/// A part is known by its name, and its page stays while the name changes.
library;

import 'package:gloss_editor/property/specs.dart';
import 'package:test/test.dart';

import '../hud/hud_screen.dart' show HudScreen;
import '../menus/menus_screen.dart' hide MenuScreen;
import '../support/screen_driver.dart';

void main() {
  Future<ScreenDriver> menu() => openMenu(
    json: menuOf(
      <Object?>[button('shop', 0, 0), button('rules', 1, 0)],
      <String, Object?>{
        'actions': <String, Object?>{
          'welcome': <Object?>[],
          'leave': <Object?>[],
        },
      },
    ),
  );

  test('the field of an id keeps the focus after Enter', () async {
    final ScreenDriver screen = await menu();
    await screen.openPart(const PartRef('components', 'rules'));
    await screen.focus('Id');
    await screen.type('Id', 'guide');
    await screen.key('Enter');
    expect(screen.file('components[1].id'), 'guide');
    expect(screen.session.ui.part.key, 'guide');
    expect(screen.focusedName, 'Id');
  });

  test('what is pressed after the typing keeps its place', () async {
    final ScreenDriver screen = await menu();
    await screen.openPart(const PartRef('components', 'rules'));
    final int page = screen.session.ui.partPage;
    await screen.edit('Id', 'guide');
    expect(screen.session.ui.part.key, 'guide');
    expect(screen.session.ui.partPage, page);
    await screen.openPart(const PartRef('components', 'shop'));
    expect(screen.session.ui.partPage, isNot(page));
  });

  test('Undo of a new name leaves the part open', () async {
    final ScreenDriver screen = await menu();
    await screen.openPart(const PartRef('components', 'rules'));
    await screen.edit('Id', 'guide');
    await screen.key('z', mod: true);
    expect(screen.file('components[1].id'), 'rules');
    expect(screen.session.ui.part.key, 'rules');
  });

  test('a name in a map does the same', () async {
    final ScreenDriver screen = await menu();
    await screen.openPart(const PartRef('actions', 'leave'));
    await screen.focus('Name');
    await screen.type('Name', 'goodbye');
    await screen.key('Enter');
    expect(screen.file('actions'), contains('goodbye'));
    expect(screen.session.ui.part.key, 'goodbye');
    expect(screen.focusedName, 'Name');
    await screen.leave();
    await screen.key('z', mod: true);
    expect(screen.session.ui.part.key, 'leave');
  });

  test('an id cannot be reset or emptied', () async {
    final ScreenDriver screen = await menu();
    await screen.openPart(const PartRef('components', 'rules'));
    expect(screen.control('Reset Id'), isNull);
    await screen.edit('Id', '');
    expect(screen.file('components[1].id'), 'rules');
    screen.expectText('A name cannot be empty.');
  });
}
