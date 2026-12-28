/// Play of a menu on its stage: what a press does, what the player gets to
/// see, and how he moves before it.
library;

import 'package:arcane_ui/arcane_ui.dart' show BoxKey, KeyPress, PlatformSlot;
import 'package:block_stage/block_stage.dart' hide StageFrame;
import 'package:gloss_editor/kinds/menu/menu_play.dart';
import 'package:gloss_editor/session/open_workspace.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_pack.dart';
import 'package:gloss_editor/stage/hud/hud_view.dart';
import 'package:gloss_editor/stage/hud/parts/anvil.dart';
import 'package:gloss_editor/stage/hud/parts/chest.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/stage/world_controller.dart';
import 'package:gloss_editor/stage/world_corners.dart';
import 'package:gloss_editor/stage/world_stage.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../containers/containers_screen.dart' as documents show openKind;
import '../support/screen_driver.dart';
import '../world/world_reading.dart';
import 'menus_screen.dart' show button, menuOf;

Map<String, Object?> _command(String command, [String trigger = 'any']) =>
    <String, Object?>{
      'type': 'command',
      'command': command,
      'source': 'player',
      'trigger': trigger,
    };

Map<String, Object?> _says(String message) => <String, Object?>{
  'type': 'message',
  'message': message,
};

/// Play of [json], with the clock held at its first tick.
Future<ScreenDriver> _open(
  Object json, {
  Map<String, (WorkspaceDocKind, Object)> others =
      const <String, (WorkspaceDocKind, Object)>{},
}) async {
  final ScreenDriver screen = await documents.openKind(
    WorkspaceDocKind.menu,
    json: json,
    others: others,
  );
  await screen.press('Play');
  await screen.see();
  await screen.ticks(0);
  return screen;
}

Map<String, Object?> _to(String mode, [String target = '']) =>
    <String, Object?>{'type': 'navigate', 'mode': mode, 'target': target};

Map<String, Object?> _part(String id, Map<String, Object?> data) =>
    <String, Object?>{
      'id': id,
      'offset': <num>[0, 0, 0],
      'data': data,
    };

extension on ScreenDriver {
  EditorStore get store => session.open!.store;

  /// The keys and the pointer of the world, whatever lies over it.
  StageInput get _world =>
      page.widgets<PlatformSlot<WorldPicture>>().single.data.input;

  Future<bool> hit(BoxKey key, {bool shift = false, String? types}) async {
    bool used = false;
    page.run(
      () => used = page.widgets<WorldStage>().single.onKey!(
        KeyPress(key, shift: shift, character: types, place: types),
      ),
    );
    await settle();
    return used;
  }

  Future<void> player() async {
    await press('Player');
    await see();
    await ticks(1);
  }

  Future<void> stand(Vector3 feet, {double yaw = 180}) async {
    page.run(() {
      world.walk.stand(feet, yaw: yaw, pitch: 0);
      world.rig.advance(.05);
    });
    await see();
    await ticks(1);
  }

  Future<void> hover(String? key) async {
    if (key == null) {
      page.run(() => _world.onLeave!());
    } else {
      final List<ScreenPoint> corners = world.seen!.cornersOf(key)!;
      double x = 0, y = 0;
      for (final ScreenPoint corner in corners) {
        x += corner.x / corners.length;
        y += corner.y / corners.length;
      }
      page.run(() => _world.onHover!(StagePoint(x, y)));
    }
    await settle();
  }

  /// Presses [id] on the screen of the player, or beside everything.
  Future<void> onScreen(Object? id) async {
    await until(() => HudPack.of(host).font != null);
    final HudSheet sheet = hud.lay(HudSheet(HudPack.of(host).font!, 640, 480));
    final HudSpot? spot = id == null
        ? null
        : sheet.spots.lastWhere((HudSpot spot) => spot.id == id);
    page.run(
      () => page.widgets<HudView>().first.onPress!(
        HudPress(
          spot == null ? 2 : spot.x + spot.width / 2,
          spot == null ? 2 : spot.y + spot.height / 2,
          sheet,
          spot: spot,
        ),
      ),
    );
    await settle();
  }

  /// Takes the ring where it is in the picture.
  Future<void> pullRing({required double y}) async {
    await see();
    final List<double> ends = (thing('lines/reach')! as StageLines).ends;
    final ScreenPoint at =
        <ScreenPoint?>[
          for (int i = 0; i < ends.length; i += 3)
            world.seen!.locate(Vector3(ends[i], ends[i + 1], ends[i + 2])),
        ].nonNulls.firstWhere(
          (ScreenPoint at) => at.x > 50 && at.x < 900 && at.y > 0 && at.y < 640,
        );
    page.run(() {
      final WorldHold hold = world.onHold!(StagePoint(at.x, at.y))!;
      hold.move(StagePoint(at.x, at.y + y));
      hold.end(keeps: true);
    });
    await settle();
  }

  Vector3 middle(String key) => written(key)!.place;
}

final Map<String, Object?> _shop = menuOf(<Object?>[
  button(
    'shop',
    -1,
    0,
    text: 'Shop',
    actions: <Object?>[
      _command('/shop left', 'left_click'),
      _command('/shop right', 'right_click'),
      _command('/shop sneak', 'shift_left_click'),
      _says('Welcome'),
    ],
  ),
  button('exit', 1, 0, text: 'Exit', actions: <Object?>[_command('/spawn')]),
]);

void main() {
  group('A press', () {
    test('runs what is under it; chat and the list say so', () async {
      final ScreenDriver screen = await _open(_shop);
      expect(screen.lines('menu/shop'), <String>['Shop']);
      screen.expectText('Nothing fired yet');
      await screen.pressOn('menu/shop');
      screen
        ..expectText('/shop left')
        ..expectText('left click')
        ..expectText('as player');
      expect(screen.shows('/shop right'), isFalse);
      expect(screen.chat, contains('Welcome'));
      await screen.pressOn('menu/shop', second: true);
      screen.expectText('/shop right');
      expect(screen.shows('/shop sneak'), isFalse);
      screen.page.mustBeSound();
    });

    test('beside everything runs nothing', () async {
      final ScreenDriver screen = await _open(_shop);
      await screen.pressAt(480, 20);
      screen.expectText('Nothing fired yet');
      expect(screen.lines('menu/shop'), <String>['Shop']);
    });

    test('a sound shows where it comes from, and what it is', () async {
      final ScreenDriver screen = await _open(
        menuOf(<Object?>[
          button(
            'bell',
            0,
            0,
            actions: <Object?>[
              <String, Object?>{
                'type': 'sound',
                'sound': 'minecraft:block.bell.use',
                'source': 'master',
                'volume': 1,
                'pitch': 1,
              },
            ],
          ),
        ]),
      );
      await screen.pressOn('menu/bell');
      await screen.ticks(2);
      expect(screen.thing('sound/waves'), isNotNull);
      expect(screen.lines('sound/name').join(), contains('block.bell.use'));
      await screen.ticks(60);
      expect(screen.all('sound'), isEmpty);
    });

    test('what waits comes later, on the screen and in the list', () async {
      final ScreenDriver screen = await _open(
        menuOf(<Object?>[
          button(
            'go',
            0,
            0,
            actions: <Object?>[
              _says('Now'),
              <String, Object?>{'type': 'delay', 'ticks': 30},
              <String, Object?>{
                'type': 'title',
                'title': 'Later',
                'fadeInTicks': 0,
                'stayTicks': 40,
                'fadeOutTicks': 0,
              },
            ],
          ),
        ]),
      );
      await screen.pressOn('menu/go');
      expect(screen.chat, contains('Now'));
      expect(screen.hud.title, isNull);
      await screen.ticks(29);
      expect(screen.hud.title, isNull);
      await screen.ticks(1);
      expect(screen.hud.title, isNotNull);
      screen.expectText('+1.5 s');
    });

    test('Enter presses what is in the middle of his view', () async {
      final ScreenDriver screen = await _open(
        menuOf(<Object?>[
          button('go', 0, -.08, actions: <Object?>[_command('/go')]),
        ]),
      );
      expect(await screen.hit(BoxKey.enter), isFalse);
      await screen.player();
      expect(await screen.hit(BoxKey.enter), isTrue);
      screen.expectText('/go');
    });
  });

  group('What comes of it', () {
    test('the next menu hangs there, and back brings the first', () async {
      final ScreenDriver screen = await _open(
        menuOf(<Object?>[
          button('on', 0, 0, actions: <Object?>[_to('push', 'armor')]),
        ]),
        others: <String, (WorkspaceDocKind, Object)>{
          'armor': (
            WorkspaceDocKind.menu,
            menuOf(<Object?>[
              button('back', 0, 0, actions: <Object?>[_to('back')]),
            ]),
          ),
        },
      );
      await screen.pressOn('menu/on');
      await screen.ticks(1);
      expect(screen.written('menu/on'), isNull);
      expect(screen.lines('menu/back'), <String>['Press']);
      screen.expectText('armor');
      await screen.see();
      await screen.pressOn('menu/back');
      await screen.ticks(1);
      expect(screen.written('menu/on'), isNotNull);
    });

    test('a chest opens over it and closes with Escape or beside it', () async {
      final ScreenDriver screen = await _open(
        menuOf(<Object?>[
          button(
            'chest',
            0,
            0,
            actions: <Object?>[
              <String, Object?>{'type': 'inventory', 'id': 'bank'},
            ],
          ),
        ]),
        others: <String, (WorkspaceDocKind, Object)>{
          'bank': (
            WorkspaceDocKind.inventory,
            <String, Object?>{
              'schemaVersion': 1,
              'revision': 1,
              'title': 'Bank',
              'resolution': '9x1',
              'mask': <String>['#........'],
              'keys': <String, Object?>{
                '#': <String, Object?>{
                  'type': 'button',
                  'icon': <String, Object?>{
                    'type': 'item',
                    'item': 'minecraft:gold_ingot',
                    'name': 'Take',
                  },
                  'actions': <Object?>[_says('You took it')],
                },
              },
              'slots': <String, Object?>{},
            },
          ),
        },
      );
      await screen.pressOn('menu/chest');
      expect((screen.hud.window! as HudChest).title.plain, 'Bank');
      await screen.onScreen(0);
      expect(screen.chat, contains('You took it'));
      expect(screen.hud.window, isNotNull);
      expect(await screen.hit(BoxKey.escape), isTrue);
      expect(screen.hud.window, isNull);
      expect(screen.written('menu/chest'), isNotNull);
      await screen.pressOn('menu/chest');
      await screen.onScreen(null);
      expect(screen.hud.window, isNull);
    });

    test('a field asks on the screen, and the answer shows', () async {
      final ScreenDriver screen = await _open(
        menuOf(
          <Object?>[
            _part('name', <String, Object?>{
              'type': 'field',
              'var': 'name',
              'prompt': 'anvil',
              'label': 'Name: {{ session.name }}',
              'initial': '',
            }),
          ],
          <String, Object?>{
            'vars': <String, Object?>{'name': "'Ann'"},
          },
        ),
      );
      screen.expectText('session.name');
      await screen.pressOn('menu/name');
      expect(screen.hud.window, isA<HudAnvil>());
      expect(await screen.hit(BoxKey.escape), isTrue);
      expect(screen.hud.window, isNull);
      await screen.ticks(10);
      expect(screen.lines('menu/name'), <String>['Name: Ann']);
    });

    test('a button that closes leaves nothing, and a press opens', () async {
      final ScreenDriver screen = await _open(
        menuOf(<Object?>[
          button(
            'close',
            0,
            0,
            actions: <Object?>[
              <String, Object?>{'type': 'close'},
            ],
          ),
        ]),
      );
      await screen.pressOn('menu/close');
      await screen.ticks(1);
      expect(screen.written('menu/close'), isNull);
      screen.expectText('Closed');
      await screen.pressAt(480, 300);
      await screen.ticks(1);
      expect(screen.written('menu/close'), isNotNull);
    });
  });

  group('The pointer', () {
    test('brings the button nearer, with its tooltip', () async {
      final ScreenDriver screen = await _open(
        menuOf(<Object?>[
          _part('go', <String, Object?>{
            'type': 'button',
            'highlightModifier': .25,
            'icon': <String, Object?>{'type': 'text', 'text': 'Go'},
            'actions': <Object?>[],
            'tooltip': <String, Object?>{
              'lines': <String>['Costs 5'],
              'delayTicks': 2,
            },
          }),
        ]),
      );
      await screen.ticks(80);
      final double before = screen.middle('menu/go').z;
      await screen.hover('menu/go');
      await screen.ticks(1);
      screen.expectText('over go');
      await screen.ticks(3);
      expect(screen.middle('menu/go').z - before, closeTo(.25, .01));
      expect(screen.lines('menu/go/tooltip'), <String>['Costs 5']);
      await screen.hover(null);
      await screen.ticks(3);
      expect(screen.middle('menu/go').z, closeTo(before, 1e-6));
      expect(screen.lines('menu/go/tooltip'), isEmpty);
      expect(screen.shows('over go'), isFalse);
    });
  });

  group('The player', () {
    test('stands before it, and it hangs before his feet', () async {
      final ScreenDriver screen = await _open(_shop);
      expect(
        screen
            .figure('player')!
            .place
            .translation
            .distanceTo(const Vector3(.5, 0, 3.5)),
        lessThan(1e-6),
      );
      expect(screen.middle('menu/shop').z, closeTo(1, .1));
      await screen.player();
      expect(screen.figure('player'), isNull);
      expect(
        screen.world.eye.place.distanceTo(const Vector3(.5, 1.62, 3.5)),
        lessThan(.01),
      );
      screen.expectText('blocks away');
    });

    test('who walks away loses it; Reopen here hangs it anew', () async {
      final ScreenDriver screen = await _open(
        menuOf(
          <Object?>[button('one', 0, 0)],
          <String, Object?>{'maxDistance': 3},
        ),
      );
      await screen.player();
      expect(screen.written('menu/one'), isNotNull);
      // Its own offset does not count, so he may go 4.3 blocks from it.
      await screen.stand(const Vector3(.5, 0, 4.7));
      expect(screen.written('menu/one'), isNotNull);
      screen.expectText('4.1 of 4.3 blocks away');
      await screen.stand(const Vector3(.5, 0, 8));
      expect(screen.written('menu/one'), isNull);
      screen.expectText('Closed by walking away');
      await screen.press('Reopen here');
      await screen.ticks(1);
      expect(screen.middle('menu/one').z, closeTo(5.5, .1));
    });

    test('one that follows him goes with him', () async {
      final ScreenDriver screen = await _open(
        menuOf(
          <Object?>[button('one', 0, 0)],
          <String, Object?>{'followPlayer': true, 'maxDistance': 3},
        ),
      );
      await screen.player();
      await screen.stand(const Vector3(2.5, 0, 3.5), yaw: 90);
      await screen.ticks(2);
      final Vector3 there = screen.middle('menu/one');
      expect(there.x, closeTo(0, .1));
      expect(there.z, closeTo(3.5, .1));
    });

    test('a menu that holds him says so', () async {
      final ScreenDriver screen = await _open(
        menuOf(
          <Object?>[button('one', 0, 0)],
          <String, Object?>{'lockPosition': true},
        ),
      );
      await screen.player();
      screen.expectText('held in place');
      expect(screen.world.holds, isTrue);
    });

    test('death and a teleport close it where it says so', () async {
      final ScreenDriver screen = await _open(
        menuOf(
          <Object?>[button('one', 0, 0)],
          <String, Object?>{'closeOnDeath': true},
        ),
      );
      await screen.own(MenuPlay.teleports, true);
      await screen.ticks(1);
      expect(screen.written('menu/one'), isNotNull);
      await screen.own(MenuPlay.dies, true);
      await screen.ticks(1);
      expect(screen.written('menu/one'), isNull);
      await screen.press('Reopen here');
      await screen.ticks(1);
      expect(screen.written('menu/one'), isNotNull);
    });
  });

  group('The document', () {
    test('a menu without components leads to Design', () async {
      final ScreenDriver screen = await _open(menuOf(<Object?>[]));
      screen.expectText('This menu is empty');
      await screen.press('Design');
      expect(screen.store.view, EditorView.visual);
    });

    test('one that hides has the sample that shows it', () async {
      final ScreenDriver screen = await _open(
        menuOf(
          <Object?>[button('one', 0, 0)],
          <String, Object?>{'show': 'viewer.health < 5'},
        ),
      );
      expect(screen.written('menu/one'), isNull);
      final String change = screen.controls
          .map((control) => control.name)
          .firstWhere((String name) => name.contains('ealth'));
      await screen.press(change);
      await screen.ticks(1);
      expect(screen.written('menu/one'), isNotNull);
    });

    test('new actions open it again, and the list says it once', () async {
      final ScreenDriver screen = await _open(_shop);
      await screen.write('components[1].data.actions', <Object?>[
        _command('/hub'),
      ]);
      expect(screen.shows('Opened again after a change'), isFalse);
      await screen.pressOn('menu/exit');
      screen.expectText('/hub');
      await screen.write('components[1].data.actions', <Object?>[]);
      await screen.write('components[1].data.actions', <Object?>[
        _command('/lobby'),
      ]);
      screen.expectText('Opened again after a change');
    });

    test('its variables stand over the list', () async {
      final ScreenDriver screen = await _open(
        menuOf(
          <Object?>[
            _part('volume', <String, Object?>{
              'type': 'slider',
              'var': 'volume',
              'min': 0,
              'max': 100,
              'step': 10,
              'width': 2,
              'label': 'Volume {{ session.volume }}',
            }),
          ],
          <String, Object?>{
            'vars': <String, Object?>{'volume': '50'},
          },
        ),
      );
      screen
        ..expectText('session.volume')
        ..expectText('50');
      await screen.pressOn('menu/volume');
      await screen.ticks(1);
      expect(screen.page.text('60').exists, isTrue);
      expect(screen.page.text('50').exists, isFalse);
    });

    test('another menu of the workspace begins from the start', () async {
      final ScreenDriver screen = await _open(
        menuOf(<Object?>[
          button('one', 0, 0, actions: <Object?>[_command('/one')]),
        ]),
        others: <String, (WorkspaceDocKind, Object)>{
          'armor': (
            WorkspaceDocKind.menu,
            menuOf(<Object?>[button('two', 0, 0)]),
          ),
        },
      );
      await screen.pressOn('menu/one');
      screen.expectText('/one');
      final OpenWorkspace open = screen.session.open!;
      final String first = open.workspace.activeId!;
      final String other = open.workspace.docs
          .firstWhere((WorkspaceDoc doc) => doc.id != first)
          .id;
      screen.page.run(() => open.store.openDocument(other));
      await screen.settle();
      await screen.ticks(1);
      expect(screen.written('menu/one'), isNull);
      expect(screen.written('menu/two'), isNotNull);
      screen.expectText('Nothing fired yet');
      screen.page.run(() => open.store.openDocument(first));
      await screen.settle();
      screen.expectText('/one');
    });
  });

  group('Lines', () {
    test('the digits turn them on', () async {
      final ScreenDriver screen = await _open(_shop);
      expect(screen.all('lines/'), isEmpty);
      for (final (String digit, String line) in const <(String, String)>[
        ('1', 'lines/box/shop'),
        ('2', 'lines/normal/shop'),
        ('3', 'lines/anchor/shop'),
        ('4', 'lines/reach'),
        ('5', 'lines/center'),
      ]) {
        expect(await screen.hit(BoxKey.other, types: digit), isTrue);
        expect(
          screen.all(line),
          digit == '4' ? isEmpty : isNotEmpty,
          reason: '$line; without a limit there is no ring',
        );
        await screen.hit(BoxKey.other, types: digit);
        expect(screen.all(line), isEmpty, reason: line);
      }
      expect(await screen.hit(BoxKey.other, types: '6'), isFalse);
    });

    test('a chosen component is pulled nearer and farther', () async {
      final ScreenDriver screen = await _open(
        menuOf(<Object?>[button('one', .333, 0), button('two', 1, 0)]),
      );
      expect(screen.all('lines/depth'), isEmpty);
      screen.page.run(() => screen.store.select('one'));
      await screen.settle();
      final int before = screen.store.undo.undoDepth;
      await screen.pull('lines/depth', x: 40);
      expect(screen.value('components[0].offset[2]'), isNot(0));
      expect(screen.value('components[0].offset[0]'), .333);
      expect(screen.store.undo.undoDepth, before + 1);
      await screen.undo();
      expect(screen.value('components[0].offset[2]'), 0);
    });

    test('a chosen component has the box that the client culls by', () async {
      final ScreenDriver screen = await _open(
        menuOf(<Object?>[
          <String, Object?>{
            'id': 'one',
            'offset': <num>[0, 0, 0],
            'data': <String, Object?>{
              'type': 'decoration',
              'icon': <String, Object?>{
                'type': 'text',
                'text': 'One',
                'style': <String, Object?>{
                  'cullingWidth': 2,
                  'cullingHeight': 1,
                },
              },
            },
          },
          button('two', 1, 0),
        ]),
      );
      expect(screen.all('lines/culled'), isEmpty);
      screen.page.run(() => screen.store.select('one'));
      await screen.settle();
      final Bounds3 box = Bounds3.around(<Vector3>[
        for (final StageThing line in screen.all('lines/culled'))
          if (line case StageLines(:final List<double> ends))
            for (int at = 0; at < ends.length; at += 3)
              Vector3(ends[at], ends[at + 1], ends[at + 2]),
      ]);
      final Vector3 text = screen.written('menu/one')!.place;
      expect(box.size.distanceTo(const Vector3(2, 1, 2)), lessThan(1e-4));
      expect(box.min.y, closeTo(text.y, 1e-4));
      screen.page.run(() => screen.store.select('two'));
      await screen.settle();
      expect(screen.all('lines/culled'), isEmpty);
    });

    test('the middle and the ring are handles', () async {
      final ScreenDriver screen = await _open(
        menuOf(
          <Object?>[button('one', 0, 0)],
          <String, Object?>{'maxDistance': 4},
        ),
      );
      await screen.hit(BoxKey.other, types: '5');
      final int before = screen.store.undo.undoDepth;
      await screen.pull('lines/center', x: 60);
      final double depth = (screen.value('offset[2]')! as num).toDouble();
      expect(depth, isNot(2.5));
      expect(screen.store.undo.undoDepth, before + 1);
      await screen.undo();
      expect(screen.value('offset[2]'), 2.5);
      await screen.hit(BoxKey.other, types: '5');
      await screen.hit(BoxKey.other, types: '4');
      await screen.pullRing(y: 40);
      expect(screen.value('maxDistance'), isNot(4));
      expect(screen.store.undo.undoDepth, before + 1);
      await screen.undo();
      expect(screen.value('maxDistance'), 4);
    });
  });
}
