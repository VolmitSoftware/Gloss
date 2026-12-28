import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/value/value_rows.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'rows_screen.dart';

const String _icon = 'components[0].data.icon';

Future<ScreenDriver> _open(Map<String, Object?>? icon) async {
  final ScreenDriver screen = await openRows(
    WorkspaceDocKind.menu,
    const <RowSpec>[IconRows(JsonPath(_icon), Words('Icon'))],
    json: <String, Object?>{
      'components': <Object?>[
        <String, Object?>{
          'id': 'one',
          'offset': <Object?>[0, 0, 0],
          'data': <String, Object?>{'type': 'decoration', 'icon': ?icon},
        },
      ],
    },
  );
  await screen.until(() => screen.session.catalogs.loaded);
  return screen;
}

void main() {
  test('another type and back brings the old settings back', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'type': 'text',
      'text': '&6Shop',
      'style': <String, Object?>{'scaleX': 2},
    });
    await screen.choose('Type', 'Item');
    expect(screen.value('$_icon.item'), 'stone');
    expect(screen.value('$_icon.style.scaleX'), 2);
    await screen.edit('Count', '5');
    await screen.choose('Type', 'Text');
    expect(screen.value('$_icon.text'), '&6Shop');
    await screen.choose('Type', 'Item');
    expect(screen.value('$_icon.count'), 5);
    screen.page.mustBeSound();
  });

  test('a creature takes no style', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'type': 'text',
      'text': 'Shop',
      'style': <String, Object?>{'scaleX': 2},
    });
    await screen.choose('Type', 'Entity');
    expect(screen.isWritten('$_icon.style'), isFalse);
    expect(screen.value('$_icon.entity'), 'minecraft:parrot');
    await screen.edit('Click width', '2');
    expect(screen.value('$_icon.width'), 2);
  });

  test('an icon can go and come back', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'type': 'text',
      'text': 'Shop',
    });
    await screen.choose('Type', 'No icon');
    expect(screen.value(_icon), isNull);
    expect(screen.shows('Gloss draws a magenta checker'), isTrue);
    await screen.choose('Type', 'Text');
    expect(screen.value('$_icon.text'), 'Shop');
  });

  test(
    'a material is found by its words and written as the game does',
    () async {
      final ScreenDriver screen = await _open(<String, Object?>{
        'type': 'item',
        'item': 'stone',
      });
      await screen.type('Material', 'diamond sword');
      await screen.key('ArrowDown');
      await screen.key('Enter');
      expect(screen.value('$_icon.item'), 'diamond_sword');
      await screen.undo();
      expect(screen.value('$_icon.item'), 'stone');
    },
  );

  test('a count outside its limits is not written', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'type': 'item',
      'item': 'stone',
    });
    await screen.type('Count', '120');
    expect(screen.shows('At most 99'), isTrue);
    expect(screen.value('$_icon.count'), isNot(120));
  });

  test('lore has lines, a name has none', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'type': 'block',
      'block': 'minecraft:stone',
    });
    await screen.edit('Name', '&aGrass');
    await screen.press('Add line');
    await screen.type('Line 1', '&7Soft');
    expect(screen.value('$_icon.name'), '&aGrass');
    expect(screen.value('$_icon.lore'), <Object?>['&7Soft']);
  });

  test('a text says how often Gloss reads it', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'type': 'text',
      'text': 'Shop',
    });
    expect(screen.shows('500ms'), isTrue);
    await screen.press('Dynamic text refresh, Default');
    await screen.edit('Dynamic text refresh', '40');
    expect(screen.value('$_icon.refreshTicks'), 40);
  });

  test('the style is folded until somebody opens it', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'type': 'text',
      'text': 'Shop',
    });
    expect(screen.control('Billboard'), isNull);
    await screen.press('Display style');
    await screen.choose('Billboard', 'Vertical');
    expect(screen.value('$_icon.style.billboard'), 'vertical');
  });

  test('a custom item says how its plugin writes an id', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      'type': 'customItem',
      'provider': 'nexo',
      'item': '',
    });
    expect(screen.shows('Example: ruby_sword'), isTrue);
    await screen.edit('Item id', 'Ruby_Sword');
    expect(screen.value('$_icon.item'), 'Ruby_Sword');
    await screen.choose('Provider', 'MMOItems');
    expect(screen.value('$_icon.provider'), 'mmoitems');
  });
}
