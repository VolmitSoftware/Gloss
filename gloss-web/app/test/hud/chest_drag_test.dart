/// The items and the lower edge of a chest in Design go where the pointer
/// brings them.
library;

import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/parts/chest.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

Map<String, Object?> _item(String id, String name) => <String, Object?>{
  'type': 'button',
  'icon': <String, Object?>{'type': 'item', 'item': id, 'name': name},
  'actions': <Object?>[],
};

final Map<String, Object?> _shop = <String, Object?>{
  'schemaVersion': 1,
  'revision': 1,
  'title': 'Shop',
  'resolution': '9x3',
  'mask': <Object?>['a        ', '    l    '],
  'keys': <String, Object?>{'a': _item('minecraft:stone', 'Stone')},
  'slots': <String, Object?>{
    '20': _item('minecraft:oak_door', 'Door'),
    '26': _item('minecraft:emerald', 'Last'),
  },
  'list': <String, Object?>{
    'area': 'l',
    'source': 'viewer.groups',
    'var': 'group',
    'pageSize': 1,
    'template': _item('minecraft:paper', 'Group'),
  },
  'variants': <Object?>[
    <String, Object?>{
      'id': 'vip',
      'when': 'false',
      'presentation': <String, Object?>{
        'slots': <String, Object?>{'0': _item('minecraft:diamond', 'Gift')},
      },
    },
  ],
};

void main() {
  late ScreenDriver screen;
  setUp(() async => screen = await openHud(WorkspaceDocKind.inventory, _shop));

  HudChest chest() => screen.onScreen.window! as HudChest;

  /// The middle of a slot.
  (int, int) at(int slot) {
    final ({int x, int y}) place = chest().slotOn(screen.sheet, slot);
    return (place.x + 8, place.y + 8);
  }

  (int, int) edge([int rows = 0]) {
    final HudSpot spot = screen.sheet.spots.singleWhere(
      (HudSpot spot) => spot.id == HudChest.edge,
    );
    return (spot.x + 88, spot.y + 5 + rows * 9);
  }

  List<int> filled() => <int>[
    for (final (int i, HudSlot slot) in chest().slots.indexed)
      if (slot.item != null) i,
  ];

  test('two items change places in one step', () async {
    await screen.dragOver(
      <(int, int)>[at(20), at(11), at(0)],
      between: () async {
        expect(chest().held, 20);
        expect(chest().tips, isFalse);
        expect(screen.file('slots.20'), isNotNull);
      },
    );
    expect(chest().held, isNull);
    expect(screen.file('slots.0'), _item('minecraft:oak_door', 'Door'));
    expect(screen.file('slots.20'), isNull);
    expect(screen.file('mask'), <Object?>[
      '         ',
      '    l    ',
      '  a      ',
    ]);
    expect(screen.session.ui.part, const PartRef('slots', '0'));
    expect(screen.issues, isEmpty);
    await screen.undo();
    expect(screen.file('slots'), _shop['slots']);
    expect(screen.file('mask'), _shop['mask']);
    screen.expectNothingWrong();
  });

  test('an item keeps its place without a way', () async {
    await screen.dragOver(<(int, int)>[at(20), at(20)]);
    expect(screen.session.ui.part, const PartRef('slots', '20'));
    expect(screen.file('slots'), _shop['slots']);
  });

  test('an item beside the window or lost on the way stays', () async {
    await screen.dragOver(<(int, int)>[at(20), at(1), (2, 2)]);
    await screen.dragOver(<(int, int)>[at(20), at(1)], lost: true);
    await screen.dragOver(
      <(int, int)>[at(20), at(1)],
      between: () async {
        await screen.focus('Slot 20, Door');
        await screen.key('Escape');
      },
    );
    expect(chest().held, isNull);
    expect(screen.file('slots'), _shop['slots']);
  });

  test('a finger moves it as well', () async {
    await screen.dragOver(<(int, int)>[at(20), at(1)], touch: true);
    expect(filled(), <int>[0, 1, 13, 26]);
  });

  test('what the list shows takes its cell along', () async {
    await screen.dragOver(<(int, int)>[at(13), at(14)]);
    expect(filled(), <int>[0, 14, 20, 26]);
    expect(screen.file('mask'), <Object?>['a        ', '     l   ']);
  });

  test('a look changes only itself, and not under the list', () async {
    await screen.openPart(const PartRef('looks', 'vip'));
    expect(filled(), <int>[0, 13]);
    await screen.dragOver(<(int, int)>[at(0), at(13)]);
    expect(filled(), <int>[0, 13]);
    await screen.dragOver(<(int, int)>[at(0), at(4)]);
    expect(filled(), <int>[4, 13]);
    expect(screen.file('slots'), _shop['slots']);
    expect(screen.file('mask'), _shop['mask']);
    expect(
      screen.session.ui.part,
      const PartRef('slots', '4', within: PartRef('looks', 'vip')),
    );
    // A press opens the list, which belongs to the document.
    await screen.dragOver(<(int, int)>[at(13), at(14)]);
    expect(screen.session.ui.part.group, 'list');
    expect(screen.file('mask'), _shop['mask']);
  });

  group('the lower edge', () {
    test('takes the rows along, and what lies below them goes', () async {
      final (int, int) from = edge(), to = edge(-1);
      await screen.dragOver(
        <(int, int)>[from, to],
        between: () async {
          expect(chest().rows, 2);
          expect(screen.file('resolution'), '9x3');
        },
      );
      expect(screen.file('resolution'), '9x2');
      expect(screen.undoLabel, 'change Rows');
      expect(screen.file('slots'), isNull);
      expect(screen.issues, isEmpty);
      await screen.undo();
      expect(screen.file('resolution'), '9x3');
      expect(screen.file('slots'), _shop['slots']);
    });

    test('ends at six rows and at the row of the list', () async {
      await screen.dragOver(<(int, int)>[edge(), edge(9)]);
      expect(screen.file('resolution'), '9x6');
      await screen.dragOver(<(int, int)>[edge(), edge(-9)]);
      expect(screen.file('resolution'), '9x2');
    });

    test('shows its grip only while the chest itself is open', () async {
      expect(chest().grips, isTrue);
      await screen.openPart(const PartRef('slots', '20'));
      expect(chest().grips, isFalse);
    });

    test('is not there for a hopper', () async {
      final ScreenDriver hopper = await openHud(
        WorkspaceDocKind.inventory,
        <String, Object?>{
          ..._shop,
          'resolution': '5x1',
          'mask': <Object?>[],
          'slots': <String, Object?>{},
          'list': null,
        },
      );
      expect(
        hopper.sheet.spots.map((HudSpot spot) => spot.id),
        isNot(contains(HudChest.edge)),
      );
    });
  });
}
