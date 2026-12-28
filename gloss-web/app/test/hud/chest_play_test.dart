import 'package:gloss_editor/kinds/inventory/chest_play.dart';
import 'package:gloss_editor/kinds/inventory/chest_run.dart';
import 'package:gloss_editor/kinds/scoreboard/game_text.dart';
import 'package:gloss_editor/property/property_context.dart';
import 'package:gloss_editor/session/document_view.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart';
import 'package:gloss_editor/stage/hud/live_hud.dart';
import 'package:gloss_editor/stage/hud/parts/chest.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

typedef _Json = Map<String, Object?>;

_Json _item(String id, [String? name]) => <String, Object?>{
  'type': 'item',
  'item': 'minecraft:$id',
  'name': ?name,
};

_Json _button(String name, List<_Json> actions) => <String, Object?>{
  'type': 'button',
  'icon': _item('stone', name),
  'actions': actions,
};

final _Json _shop = <String, Object?>{
  'schemaVersion': 1,
  'revision': 1,
  'title': 'Shop',
  'resolution': '9x1',
  'mask': <String>['..#######'],
  'keys': <String, Object?>{
    '#': <String, Object?>{'type': 'decoration', 'icon': _item('dirt', ' ')},
  },
  'list': <String, Object?>{
    'area': '.',
    'var': 'entry',
    'source': "['a', 'b', 'c']",
    'template': _button('&f{{ entry }}', <_Json>[
      <String, Object?>{'type': 'message', 'message': '&aBought {{ entry }}'},
    ]),
  },
  'slots': <String, Object?>{
    '4': _button('Next', <_Json>[
      <String, Object?>{'type': 'navigate', 'mode': 'page', 'target': 'next'},
    ]),
    '5': _button('Close', <_Json>[
      <String, Object?>{'type': 'close'},
    ]),
    '6': <String, Object?>{
      'type': 'toggle',
      'condition': 'on',
      'expectedValue': 'off',
      'trueIcon': _item('lime_dye', 'On'),
      'falseIcon': _item('gray_dye', 'Off'),
      'trueActions': <_Json>[
        <String, Object?>{'type': 'command', 'command': 'fly on'},
      ],
      'falseActions': <_Json>[
        <String, Object?>{'type': 'command', 'command': '/fly off'},
      ],
    },
    '7': _button('Sides', <_Json>[
      <String, Object?>{
        'type': 'message',
        'message': 'left',
        'trigger': 'left_click',
      },
      <String, Object?>{
        'type': 'message',
        'message': 'shift right',
        'trigger': 'shift_right_click',
      },
    ]),
    '8': _button('Other', <_Json>[
      <String, Object?>{'type': 'navigate', 'target': 'other'},
    ]),
  },
};

final _Json _other = <String, Object?>{
  'schemaVersion': 1,
  'revision': 1,
  'title': 'Other',
  'resolution': '5x1',
  'mask': <String>['#####'],
  'keys': <String, Object?>{},
  'slots': <String, Object?>{
    '0': _button('Back', <_Json>[
      <String, Object?>{'type': 'navigate', 'mode': 'back'},
    ]),
  },
};

Future<ScreenDriver> _play() async {
  final ScreenDriver screen = await openHud(
    WorkspaceDocKind.inventory,
    _shop,
    beside: <String, _Json>{'other': _other},
  );
  screen.page.run(() => screen.session.showView(EditorView.preview));
  await screen.settle();
  expect(screen.page.widgets<ChestPlay>(), hasLength(1));
  return screen;
}

HudSpot _on(int slot) => HudSpot(slot, 0, 0, 16, 16);

extension on ScreenDriver {
  HudChest? get chest => onScreen.window as HudChest?;
  List<String?> items(int from, int to) => <String?>[
    for (final HudSlot slot in chest!.slots.sublist(from, to))
      slot.item == null ? null : slot.tooltip.first.plain,
  ];
  List<String> get said => <String>[...?onScreen.chat?.spoken];
}

void main() {
  test('a press runs the actions, and the screen answers', () async {
    final ScreenDriver screen = await _play();
    expect(screen.items(0, 2), <String>['a', 'b']);
    await screen.pressStage('Slot 1, b');
    expect(screen.said, <String>['Bought b']);
    screen.expectNothingWrong();
  });

  test('pages stop at the last one', () async {
    final ScreenDriver screen = await _play();
    await screen.pressStage('Slot 4, Next');
    expect(screen.items(0, 2), <String?>['c', null]);
    await screen.pressStage('Slot 4, Next');
    expect(screen.items(0, 2), <String?>['c', null]);
  });

  test('a toggle runs the list of its side and flips', () async {
    final ScreenDriver screen = await _play();
    expect(screen.items(6, 7), <String>['Off']);
    await screen.pressStage('Slot 6, Off');
    expect(screen.items(6, 7), <String>['On']);
    await screen.pressStage('Slot 6, On');
    expect(screen.items(6, 7), <String>['Off']);
    expect(screen.said, <String>['/fly on', '/fly off']);
  });

  test('a closed chest opens again with a press on the world', () async {
    final ScreenDriver screen = await _play();
    await screen.pressStage('Slot 4, Next');
    await screen.pressStage('Slot 5, Close');
    expect(screen.chest, isNull);
    screen.page.widgets<HudView>().single.onPress!(
      HudPress(10, 10, screen.sheet, spot: screen.sheet.at(10, 10)),
    );
    await screen.settle();
    expect(screen.items(0, 2), <String>['a', 'b']);
  });

  test('Escape closes the chest', () async {
    final ScreenDriver screen = await _play();
    await screen.pressStage('Slot 4, Next');
    await screen.key('Escape');
    expect(screen.chest, isNull);
    await screen.key('Enter');
    expect(screen.items(0, 2), <String>['a', 'b']);
  });

  test('the four clicks are told apart', () async {
    final ScreenDriver screen = await _play();
    Future<void> press({bool second = false, bool shift = false}) {
      final HudSpot spot = screen.sheet.spots.firstWhere(
        (HudSpot spot) => spot.id == 7,
      );
      screen.page.widgets<HudView>().single.onPress!(
        HudPress(0, 0, screen.sheet, spot: spot, second: second, shift: shift),
      );
      return screen.settle();
    }

    await press();
    await press(second: true);
    await press(shift: true);
    await press(second: true, shift: true);
    expect(screen.said, <String>['left', 'shift right']);
  });

  test('navigate opens another chest of the workspace, and back', () async {
    final ScreenDriver screen = await _play();
    await screen.pressStage('Slot 8, Other');
    expect(screen.chest!.title.plain, 'Other');
    await screen.pressStage('Slot 0, Back');
    expect(screen.chest!.title.plain, 'Shop');
  });

  test('it can begin with a chest that is not the open document', () async {
    final ScreenDriver screen = await _play();
    final ChestRun run = ChestRun(
      screen.session,
      screen.store,
      (String text, {int color = 0}) => HudLine.plain(text),
      opens: 'other',
    );
    addTearDown(run.dispose);
    final PropertyContext part = screen.page
        .widgets<ChestPlay>()
        .single
        .context;
    HudChest? window() => run.windowFor(GameText(part, 0)) as HudChest?;
    expect(window()!.title.plain, 'Other');
    expect(run.other, 'other');
  });

  test('its texts read what it was opened with', () async {
    final ScreenDriver screen = await openHud(
      WorkspaceDocKind.inventory,
      <String, Object?>{
        'schemaVersion': 1,
        'revision': 1,
        'title': 'Page {{ args.page }} of {{ args.of }}',
        'resolution': '9x1',
      },
    );
    screen.page.run(() => screen.session.showView(EditorView.preview));
    await screen.settle();
    final ChestRun run = ChestRun(
      screen.session,
      screen.store,
      (String text, {int color = 0}) => HudLine.plain(text),
      args: const <String, Object?>{'page': 2, 'of': 'all'},
    );
    addTearDown(run.dispose);
    final PropertyContext part = screen.page
        .widgets<ChestPlay>()
        .single
        .context;
    String title() =>
        (run.windowFor(GameText(part, 0))! as HudChest).title.plain;
    expect(title(), 'Page 2 of all');
    run.reopen();
    expect(title(), 'Page 2 of all');
  });

  test(
    'it writes on the screen of somebody else, who hears of presses',
    () async {
      final ScreenDriver screen = await _play();
      HudLine read(String text, {int color = 0}) => HudLine.plain(text);
      final LiveHud shown = LiveHud(read);
      addTearDown(shown.dispose);
      final List<(String, int)> pressed = <(String, int)>[];
      final ChestRun run = ChestRun(
        screen.session,
        screen.store,
        read,
        live: shown,
        onPressed: (String chest, int slot) => pressed.add((chest, slot)),
      );
      final PropertyContext part = screen.page
          .widgets<ChestPlay>()
          .single
          .context;
      final HudChest window = run.windowFor(GameText(part, 0))! as HudChest;
      expect(window.title.plain, 'Shop');
      screen.page.run(
        () => run.press(HudPress(0, 0, screen.sheet, spot: _on(0))),
      );
      expect(pressed, <(String, int)>[(screen.store.menuId, 0)]);
      expect(shown.chatAt(double.infinity).single.text.plain, '§aBought a');
      run.dispose();
      shown.clear();
    },
  );

  test('an action sends a surface of the workspace', () async {
    final ScreenDriver screen = await openHud(
      WorkspaceDocKind.inventory,
      <String, Object?>{
        ..._other,
        'slots': <String, Object?>{
          '0': _button('Ring', <_Json>[
            for (final String id in const <String>['bell', 'off', 'gone'])
              <String, Object?>{'type': 'surface', 'surface': id},
          ]),
        },
      },
      others: <(WorkspaceDocKind, String, _Json)>[
        for (final (String id, Object show) in const <(String, Object)>[
          ('bell', true),
          ('off', '1 > 2'),
        ])
          (
            WorkspaceDocKind.surface,
            id,
            <String, Object?>{
              'schemaVersion': 1,
              'revision': 1,
              'surface': 'bossbar',
              'select': <String, Object?>{'priority': 0, 'when': 'true'},
              'show': show,
              'presentation': <String, Object?>{
                'title': '&c$id rings',
                'progress': '0.5',
                'ttlTicks': 60,
              },
            },
          ),
      ],
    );
    screen.page.run(() => screen.session.showView(EditorView.preview));
    await screen.settle();
    await screen.pressStage('Slot 0, Ring');
    expect(screen.onScreen.bossBars.single.name.plain, 'bell rings');
    expect(screen.onScreen.bossBars.single.progress, .5);
  });
}
