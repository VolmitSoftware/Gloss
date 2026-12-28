import 'package:arcane_ui/arcane_ui.dart' show BoxArea;
import 'package:gloss_editor/stage/hud/hud_pack.dart';
import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart';
import 'package:gloss_editor/stage/hud/parts/chest.dart';
import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'containers_screen.dart';

const Map<String, Object?> _shop = <String, Object?>{
  'schemaVersion': 1,
  'revision': 3,
  'title': '&8Shop {{ viewer.name }}',
  'resolution': '9x2',
  'mask': <String>['###...###', '         '],
  'keys': <String, Object?>{
    '#': <String, Object?>{
      'type': 'decoration',
      'icon': <String, Object?>{
        'type': 'item',
        'item': 'minecraft:gray_stained_glass_pane',
        'name': ' ',
      },
    },
  },
  'slots': <String, Object?>{
    '10': <String, Object?>{
      'type': 'button',
      'note': 'kept',
      'icon': <String, Object?>{
        'type': 'item',
        'item': 'minecraft:diamond_sword',
        'name': '&bSword',
        'count': 3,
      },
      'actions': <Object?>[
        <String, Object?>{'type': 'message', 'message': 'Bought'},
      ],
    },
  },
  'variants': <Object?>[
    <String, Object?>{
      'id': 'sale',
      'when': 'viewer.level >= 100',
      'presentation': <String, Object?>{
        'title': '&cSale',
        'mask': <String>['##.....##'],
        'slots': <String, Object?>{
          '1': <String, Object?>{
            'type': 'button',
            'icon': <String, Object?>{
              'type': 'item',
              'item': 'minecraft:emerald',
            },
          },
        },
      },
    },
  ],
};

Future<ScreenDriver> _open({Object? json = _shop, double width = 1440}) async {
  final ScreenDriver screen = await openKind(
    WorkspaceDocKind.inventory,
    json: json,
    width: width,
  );
  await screen.until(() => HudPack.of(screen.session.host).font != null);
  return screen;
}

HudChest _chest(ScreenDriver screen) =>
    screen.page.widgets<HudView>().single.now().window! as HudChest;

List<HudSlot> _cells(ScreenDriver screen) => _chest(screen).slots;

List<String?> _items(ScreenDriver screen, int from, int to) => <String?>[
  for (final HudSlot cell in _cells(screen).sublist(from, to)) cell.item?.name,
];

String _title(ScreenDriver screen) => _chest(screen).title.plain;

void main() {
  test('the window has the items of the mask and of the slots', () async {
    final ScreenDriver screen = await _open();
    expect(_title(screen), 'Shop Builder');
    expect(_items(screen, 0, 11), <String?>[
      for (int slot = 0; slot < 3; slot++) 'Gray stained glass pane',
      null,
      null,
      null,
      for (int slot = 6; slot < 9; slot++) 'Gray stained glass pane',
      null,
      'Diamond sword',
    ]);
    final HudSlot sword = _cells(screen)[10];
    expect(sword.label, 'Slot 10, Sword');
    expect(sword.item!.count, 3);
    // As the game's own tooltip has it.
    expect(
      <String>[for (final HudLine line in sword.tooltip) line.plain],
      <String>[
        'Sword',
        '',
        'When in Main Hand:',
        ' 7 Attack Damage',
        ' 1.6 Attack Speed',
      ],
    );
    expect(_cells(screen)[3].label, 'Slot 3, empty');
  });

  test('a press on a slot opens what fills it', () async {
    final ScreenDriver screen = await _open();
    await screen.press('Slot 10, Sword');
    expect(screen.session.ui.part, const PartRef('slots', '10'));
    await screen.press('Slot 0, Gray stained glass pane');
    expect(screen.session.ui.part, const PartRef('keys', '#'));
    await screen.press('Slot 3, empty');
    expect(screen.session.ui.part, PartRef.document);
  });

  test('a press on an empty slot offers what can fill it', () async {
    final ScreenDriver screen = await _open();
    screen.page.window.place(
      HudView.idOf('slot-3'),
      const BoxArea(300, 200, 36, 36),
    );
    await screen.press('Slot 3, empty');
    await screen.press('Add Toggle in slot 3');
    expect(screen.session.ui.part, const PartRef('slots', '3'));
    expect(screen.file('slots.3.type'), 'toggle');
  });

  test('the arrow keys go from slot to slot', () async {
    final ScreenDriver screen = await _open();
    await screen.focus('Slot 0, Gray stained glass pane');
    await screen.key('ArrowDown');
    expect(screen.focusedName, 'Slot 9, empty');
    await screen.key('ArrowRight');
    expect(screen.focusedName, 'Slot 10, Sword');
    await screen.key('ArrowUp');
    await screen.key('ArrowLeft');
    expect(screen.focusedName, 'Slot 0, Gray stained glass pane');
  });

  test('a key gets another character, in the mask as well', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(const PartRef('keys', '#'));
    await screen.edit('Key', 'ab');
    screen.expectText('A key is one character of the mask.');
    await screen.edit('Key', '.');
    screen.expectText('. already stands in the mask.');
    await screen.edit('Key', 'G');
    expect(screen.file('mask'), <String>['GGG...GGG', '         ']);
    // This look has a mask of its own and takes the keys of the document.
    expect(screen.file('variants[0].presentation.mask'), <String>['GG.....GG']);
    expect((screen.file('keys')! as Map<String, Object?>).keys, <String>['G']);
    expect(screen.session.ui.part, const PartRef('keys', 'G'));
    await screen.undo();
    expect(screen.file(''), _shop);
  });

  test('a slot moves inside the window only', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(const PartRef('slots', '10'));
    await screen.edit('Slot', '18');
    screen.expectText('Slots go from 0 to 17.');
    expect(screen.file('slots["10"]'), isNotNull);
    await screen.edit('Slot', '4');
    expect(screen.file('slots["4"].note'), 'kept');
    expect(_items(screen, 4, 5), <String?>['Diamond sword']);
  });

  test('a button becomes a toggle and keeps its item and actions', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(const PartRef('slots', '10'));
    final Object? before = screen.file('slots["10"]');
    await screen.press('Toggle');
    final Map<String, Object?> toggle =
        screen.file('slots["10"]')! as Map<String, Object?>;
    expect(toggle['type'], 'toggle');
    expect(toggle['note'], 'kept');
    expect(toggle.containsKey('icon'), isFalse);
    expect((toggle['trueIcon']! as Map<String, Object?>)['name'], '&bSword');
    expect(toggle['falseActions'], toggle['trueActions']);
    await screen.press('Button');
    expect(screen.file('slots["10"]'), before);
    await screen.undo();
    await screen.undo();
    expect(screen.file(''), _shop);
  });

  test('a toggle shows the icon of its state', () async {
    final ScreenDriver screen = await _open(
      json: <String, Object?>{
        ..._shop,
        'slots': <String, Object?>{
          '0': <String, Object?>{
            'type': 'toggle',
            'condition': '{{ viewer.world }}',
            'expectedValue': 'World',
            'trueIcon': <String, Object?>{
              'type': 'item',
              'item': 'minecraft:lime_dye',
            },
            'falseIcon': <String, Object?>{
              'type': 'item',
              'item': 'minecraft:gray_dye',
            },
          },
        },
      },
    );
    expect(_items(screen, 0, 1), <String?>['Lime dye']);
    screen.page.run(() => screen.session.sample.world = 'nether');
    await screen.settle();
    expect(_items(screen, 0, 1), <String?>['Gray dye']);
  });

  test('new keys and slots take a free name, copies as well', () async {
    final ScreenDriver screen = await _open();
    await screen.add('keys', what: 'Button');
    expect(screen.session.ui.part, const PartRef('keys', 'A'));
    await screen.add('slots', what: 'Decoration');
    // The first slot that the mask leaves empty.
    expect(screen.session.ui.part, const PartRef('slots', '3'));
    final OpenPart sword = screen.tree.find(const PartRef('slots', '10'))!;
    screen.page.run(() => screen.tree.duplicate(sword));
    await screen.settle();
    expect(screen.session.ui.part, const PartRef('slots', '11'));
    expect(screen.file('slots["11"].note'), 'kept');
    expect(
      <String>[for (final PartLine line in screen.lines('slots')) line.name],
      <String>['Slot 3', 'Slot 10', 'Slot 11'],
    );
  });

  test('the list fills its cells with the entries of its source', () async {
    final ScreenDriver screen = await _open();
    expect(screen.lines('list').single.muted, isTrue);
    await screen.openPart(const PartRef('list', 'list'));
    await screen.press('Enabled');
    // The one character of the mask without an item.
    expect(screen.file('list.area'), '.');
    expect(screen.lines('list').single.muted, isFalse);
    expect(
      <String>[
        for (final HudSlot cell in _cells(screen).sublist(3, 6))
          cell.tooltip.first.plain,
      ],
      <String>['stone', 'dirt', 'oak_log'],
    );
    await screen.type('Page size', '2');
    expect(_cells(screen)[5].item, isNull);
    await screen.edit('Variable', 'Entry');
    expect(screen.file('list.var'), 'entry');
    await screen.press('Slot 3, stone');
    expect(screen.session.ui.part, const PartRef('list', 'list'));
    await screen.press('Enabled');
    expect(screen.file('list'), isNull);
    await screen.undo();
    expect(screen.file('list.pageSize'), 2);
  });

  test('an open look is drawn, else the one whose condition holds', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(const PartRef('looks', 'sale'));
    expect(_title(screen), 'Sale');
    expect(_items(screen, 0, 4), <String?>[
      'Gray stained glass pane',
      'Emerald',
      null,
      null,
    ]);
    // Its slots take the place of those of the document.
    expect(_items(screen, 10, 11), <String?>[null]);
    await screen.press('Slot 1, Emerald');
    expect(
      screen.session.ui.part,
      const PartRef('slots', '1', within: PartRef('looks', 'sale')),
    );
    expect(_title(screen), 'Sale');
    await screen.openPart(PartRef.document);
    expect(_title(screen), 'Shop Builder');
    screen.page.run(() => screen.session.sample.level = 100);
    await screen.settle();
    expect(_title(screen), 'Sale');
    await screen.openPart(const PartRef('slots', '10'));
    expect(_title(screen), 'Shop Builder');
  });

  test('a look starts with the slots of the document', () async {
    final ScreenDriver screen = await _open();
    await screen.add('looks');
    const PartRef look = PartRef('looks', 'variant');
    expect(screen.session.ui.part, look);
    expect(screen.file('variants[1].presentation'), <String, Object?>{
      'slots': _shop['slots'],
    });
    // Its first key brings the ones of the document along, which it had till
    // now.
    await screen.add('keys', what: 'Decoration', within: look);
    expect(
      (screen.file('variants[1].presentation.keys')! as Map<String, Object?>)
          .keys,
      <String>['#', 'A'],
    );
    expect((screen.file('keys')! as Map<String, Object?>).keys, <String>['#']);
  });

  test('refresh ticks stay between 0 and 1200', () async {
    final ScreenDriver screen = await _open();
    await screen.openPart(PartRef.document);
    await screen.press('Refresh');
    await screen.type('Conditions', '40');
    expect(screen.file('refresh.conditionsTicks'), 40);
    await screen.edit('Conditions', '1201');
    expect(screen.file('refresh.conditionsTicks'), lessThanOrEqualTo(1200));
    await screen.press('All content');
    expect(screen.file('refresh.mode'), 'always');
  });

  test('a phone has the window and the settings one after the other', () async {
    final ScreenDriver screen = await _open(width: 390);
    expect(_title(screen), 'Shop Builder');
    await screen.press('Slot 10, Sword');
    expect(screen.session.ui.part, const PartRef('slots', '10'));
  });
}
