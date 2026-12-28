import 'dart:convert';

import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/kinds/hologram/hologram_boxes.dart';
import 'package:gloss_editor/model/gloss_hologram.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/stage/hud/parts/chat.dart';
import 'package:gloss_editor/stage/hud/parts/chest.dart';
import 'package:gloss_editor/stage/sample.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../hud/hud_screen.dart' show openHud;
import '../support/editor_fixture.dart' show fixtureText;
import '../support/screen_driver.dart';
import 'world_reading.dart';

Future<ScreenDriver> _open({
  double width = 1440,
  bool touch = false,
  EditorMode? mode,
}) =>
    openKind(WorkspaceDocKind.hologram, width: width, touch: touch, mode: mode);

const Map<String, Object?> _night = <String, Object?>{
  'id': 'night',
  'when': 'world.time > 13000',
  'presentation': <String, Object?>{
    'lines': <Object?>['&9Closed'],
  },
};

void main() {
  test('the stage has the lines of the file, on its anchor', () async {
    final ScreenDriver screen = await _open();
    expect(screen.lines('hologram'), <String>['Market', 'Trade supplies here']);
    final WorldText text = screen.written('hologram')!;
    expect(text.billboard, Billboard.center);
    // As high over the ground as the file says, and never lower than a block.
    expect(text.place, const Vector3(.5, 1, .5));
    await screen.write('anchor.position', <Object?>[8, 70.4, -3]);
    expect(screen.written('hologram')!.place.y, closeTo(1.4, 1e-9));
    expect(screen.figure('person'), isNotNull);
    screen.page.mustBeSound();
  });

  test('the box lies behind the text, and the opacity is for both', () async {
    final ScreenDriver screen = await _open();
    await screen.write('box', <String, Object?>{
      'enabled': true,
      'padding': 4,
      'borderWidth': 1,
      'backgroundArgb': '#FF112233',
      'borderArgb': '#FFAABBCC',
    });
    final List<StageThing> box = screen.all('hologram/box-');
    // The plate and the four sides around it.
    expect(box, hasLength(5));
    expect((box.first as WorldText).plate, 0xFF112233);
    expect((box.last as WorldText).plate, 0xFFAABBCC);
    await screen.write('style.textOpacity', 51);
    expect(screen.written('hologram')!.opacity, closeTo(.2, 1e-9));
    expect((screen.thing('hologram/box-0')! as WorldText).plate, 0x33112233);
  });

  test('a line can be an item, a head, a block or a creature', () async {
    final ScreenDriver screen = await _open();
    await screen.write('lines', <Object?>[
      '&6Mixed',
      <String, Object?>{
        'item': <String, Object?>{'type': 'item', 'item': 'diamond'},
        'scale': .3,
      },
      <String, Object?>{'head': 'Builder', 'scale': .3},
      <String, Object?>{'block': 'minecraft:gold_block', 'scale': .3},
      <String, Object?>{'entity': 'minecraft:zombie', 'scale': .25},
      <String, Object?>{'text': '&7Small', 'scale': .5},
    ]);
    await screen.see();
    expect(
      <int, String>{
        for (int line = 0; line < 6; line++)
          if (screen.thing('hologram/line-$line') case Figure(
            :final List<FigurePart> parts,
          ))
            line: parts.first.texture,
      },
      <int, String>{1: 'items', 2: 'player', 3: 'blocks', 4: 'zombie'},
    );
    // The line with a scale has a display of its own and leaves its rows free.
    expect(screen.lines('hologram/line-5'), <String>['Small']);
    expect(screen.lines('hologram'), isNot(contains('Small')));
  });

  test('a line that is no object is a barrier and breaks nothing', () async {
    final ScreenDriver screen = await _open();
    await screen.see();
    await screen.write('lines', <Object?>[
      'Fine',
      <String, Object?>{'item': 'minecraft:diamond'},
      <String, Object?>{
        'item': <String, Object?>{'type': 'ite'},
      },
    ]);
    expect(screen.lines('hologram').first, 'Fine');
    for (final int line in <int>[1, 2]) {
      expect(screen.figure('hologram/line-$line')!.parts.first.name, 'barrier');
    }
    screen.page.mustBeSound();
  });

  test('beyond its view distance nothing is there, and that is said', () async {
    final ScreenDriver screen = await _open();
    await screen.write('viewDistance', 24);
    await screen.sample((Sample sample) => sample.distance = 25);
    expect(screen.thing('hologram'), isNull);
    expect(screen.shows('Hidden beyond 24 blocks'), isTrue);
    await screen.sample((Sample sample) => sample.distance = 20);
    expect(screen.thing('hologram'), isNotNull);
  });

  test('a look shows by its condition, or because it is open', () async {
    final ScreenDriver screen = await _open();
    await screen.write('variants', <Object?>[_night]);
    expect(screen.lines('hologram').first, 'Market');

    await screen.sample((Sample sample) => sample.time = 18000);
    expect(screen.lines('hologram'), <String>['Closed']);
    expect(screen.shows('night, by its condition'), isTrue);

    await screen.sample((Sample sample) => sample.time = 6000);
    await screen.openPart(const PartRef('looks', 'night'));
    expect(screen.lines('hologram'), <String>['Closed']);
    expect(screen.shows('night'), isTrue);
  });

  test('a new look keeps only what differs', () async {
    final ScreenDriver screen = await _open();
    await screen.addPart('looks');
    expect(screen.value('variants[0].id'), 'variant');
    expect(screen.value('variants[0].when'), 'viewer.healthPercent <= 25');
    expect(screen.value('variants[0].presentation'), isEmpty);
    // Everything stands on "Same as Default". Turning that off for the lines
    // starts with the ones of Default.
    await screen.press('Same as Default, Lines');
    expect(screen.value('variants[0].presentation.lines'), <Object?>[
      '&6Market',
      '&7Trade supplies here',
    ]);
    await screen.undo();
    expect(screen.value('variants[0].presentation'), isEmpty);
  });

  test('the first page takes the lines, because Gloss refuses both', () async {
    final ScreenDriver screen = await _open();
    await screen.addPart('pages');
    expect(screen.value('lines'), isEmpty);
    expect(screen.value('pages[0].lines'), <Object?>[
      '&6Market',
      '&7Trade supplies here',
    ]);
    await screen.addPart('pages');
    expect(screen.value('pages[1].id'), 'page-2');
    expect(screen.lines('hologram'), <String>['Text']);
    expect(screen.shows('page-2'), isTrue);

    await screen.openPart(PartRef.document);
    expect(screen.lines('hologram').first, 'Market');
    await screen.undo();
    await screen.undo();
    expect(screen.value('pages'), isNull);
    expect(screen.value('lines'), hasLength(2));
  });

  test('nothing is drawn while the show condition is false', () async {
    final ScreenDriver screen = await _open();
    await screen.write('show', "inGroup('viewer', 'vip')");
    expect(
      screen.shows('The show condition is false for this sample.'),
      isTrue,
    );
    await screen.press('Open Sample');
    expect(screen.controls.map((control) => control.name), contains('Groups'));

    await screen.sample((Sample sample) => sample.groups = <String>{'vip'});
    expect(screen.lines('hologram').first, 'Market');
  });

  test('angles that the turn of the display leaves out say so', () async {
    final ScreenDriver screen = await _open();
    await screen.press('Rotation');
    expect(screen.shows('Unused by this billboard mode'), isTrue);
    await screen.write('style.billboard', 'fixed');
    expect(screen.shows('Unused by this billboard mode'), isFalse);
    await screen.edit('Yaw', '90');
    expect(screen.value('yaw'), 90);
    expect(screen.written('hologram')?.billboard, Billboard.fixed);
    expect(screen.written('hologram')?.yaw, 90);
    // Its back is to the camera, which stands in the south.
    await screen.edit('Yaw', '180');
    expect(screen.shows('It cannot be seen from behind.'), isTrue);
    await screen.edit('Yaw', '0');
    expect(screen.shows('It cannot be seen from behind.'), isFalse);
  });

  test(
    'typing in Properties moves the hologram, and Undo moves it back',
    () async {
      final ScreenDriver screen = await _open();
      await screen.edit('Position Y', '70.5');
      expect(screen.value('anchor.position'), <Object?>[0, 70.5, 0]);
      await screen.key('z', mod: true);
      expect(screen.value('anchor.position'), <Object?>[0, 0, 0]);
    },
  );

  group('a click', () {
    const Map<String, Object?> hello = <String, Object?>{
      'type': 'message',
      'message': '&aWelcome',
    };

    Future<ScreenDriver> play(List<Object?> actions) async {
      final ScreenDriver screen = await _open();
      await screen.see();
      await screen.write('actions', actions);
      await screen.press('Player');
      await screen.see();
      return screen;
    }

    Iterable<String> chat(ScreenDriver screen) =>
        screen.hud.chat?.lines.map((HudChatLine line) => line.text.plain) ??
        const <String>[];

    test('runs the actions, and their message is in the chat', () async {
      final ScreenDriver screen = await play(<Object?>[hello]);
      expect(chat(screen), isEmpty);
      await screen.pressOn('hologram/press-0');
      expect(chat(screen), <String>['Welcome']);
    });

    test('is told from the other button and from a sneaking one', () async {
      final ScreenDriver screen = await play(<Object?>[
        <String, Object?>{...hello, 'trigger': 'right_click'},
        <String, Object?>{
          'type': 'message',
          'message': 'Low',
          'trigger': 'shift_left_click',
        },
      ]);
      await screen.pressOn('hologram/press-0');
      expect(chat(screen), isEmpty);
      await screen.pressOn('hologram/press-0', second: true);
      expect(chat(screen), <String>['Welcome']);
      await screen.sample((Sample sample) => sample.sneaks = true);
      await screen.pressOn('hologram/press-0');
      expect(chat(screen), <String>['Welcome', 'Low']);
    });

    test('opens a dialog before him, and Escape closes it', () async {
      final ScreenDriver screen = await play(<Object?>[
        <String, Object?>{
          'type': 'dialog',
          'title': 'Trade',
          'body': <Object?>['Sell it?'],
          'buttons': <Object?>[
            <String, Object?>{
              'label': 'Yes',
              'actions': <Object?>[hello],
            },
          ],
        },
      ]);
      expect(screen.hud.window, isNull);
      await screen.pressOn('hologram/press-0');
      expect(screen.hud.window, isNotNull);
      await screen.key('Escape');
      expect(screen.hud.window, isNull);
    });

    test('opens a chest of the workspace', () async {
      final ScreenDriver screen = await openHud(
        WorkspaceDocKind.hologram,
        <String, Object?>{
          'schemaVersion': 3,
          'anchor': <String, Object?>{
            'world': 'world',
            'position': <num>[0, 1, 0],
          },
          'lines': <Object?>['Shop'],
          'actions': <Object?>[
            <String, Object?>{'type': 'inventory', 'id': 'shop'},
          ],
        },
        others: <(WorkspaceDocKind, String, Map<String, Object?>)>[
          (
            WorkspaceDocKind.inventory,
            'shop',
            jsonDecode(fixtureText(WorkspaceDocKind.inventory))
                as Map<String, Object?>,
          ),
        ],
      );
      await screen.press('Player');
      await screen.see();
      await screen.pressOn('hologram/press-0');
      expect(screen.hud.window, isA<HudChest>());
      await screen.key('Escape');
      expect(screen.hud.window, isNull);
    });

    test('turns the page', () async {
      final ScreenDriver screen = await play(<Object?>[
        <String, Object?>{'type': 'navigate', 'mode': 'page', 'target': 'next'},
      ]);
      await screen.write('lines', <Object?>[]);
      await screen.write('pages', <Object?>[
        for (final String id in <String>['a', 'b', 'c'])
          <String, Object?>{
            'id': id,
            'lines': <Object?>['Page $id'],
            if (id == 'b') 'show': false,
          },
      ]);
      expect(screen.lines('hologram'), <String>['Page a']);
      await screen.pressOn('hologram/press-0');
      expect(screen.lines('hologram'), <String>['Page c']);
      expect(screen.shows('c'), isTrue);
      await screen.pressOn('hologram/press-0');
      expect(screen.lines('hologram'), <String>['Page a']);
    });

    test('needs somebody who is near', () async {
      final ScreenDriver screen = await play(<Object?>[hello]);
      expect(screen.thing('hologram/press-0'), isNotNull);
      await screen.press('Orbit');
      expect(screen.thing('hologram/press-0'), isNull);
      await screen.sample((Sample sample) => sample.distance = 20);
      await screen.press('Player');
      await screen.see();
      expect(screen.thing('hologram/press-0'), isNull);
    });

    test('shows the row of the line in Orbit', () async {
      final ScreenDriver screen = await _open();
      await screen.see();
      await screen.write('lines', <Object?>[
        'One',
        <String, Object?>{'text': 'Two', 'show': false},
        'Three',
        <String, Object?>{'block': 'minecraft:stone'},
      ]);
      await screen.see();
      await screen.pressOn('hologram/line-2');
      expect(screen.session.ui.reveal?.path.text, 'lines[3]');
    });
  });

  test('the boxes stand where the server puts them', () {
    final GlossHologramDoc doc = GlossHologramDoc.fromJson(<String, Object?>{
      'schemaVersion': 3,
      'lines': <Object?>['a', 'b'],
      'actions': <Object?>[],
      'hitbox': <String, Object?>{'height': .5, 'perLine': true},
    });
    // `hitboxOrigin`: the foot of the entity is offset - height / 2.
    final List<Bounds3> boxes = HologramBoxes(doc).around(Vector3.zero);
    expect(boxes.map((Bounds3 box) => (box.min.y, box.max.y)), <Object>[
      (0.0, .5),
      (-.5, 0.0),
    ]);
    expect(boxes.first.max.x, .6);
    final HologramBoxes one = HologramBoxes(
      GlossHologramDoc.fromJson(<String, Object?>{
        'schemaVersion': 3,
        'lines': <Object?>['a', 'b'],
      }),
    );
    expect(one.around(Vector3.zero).single.min.y, -.175);
  });

  group('handles', () {
    test('move the hologram, and the meadow stays', () async {
      final ScreenDriver screen = await _open();
      await screen.see();
      await screen.write('anchor.position', <Object?>[100, 70, -40]);
      expect(screen.thing('hologram/foot'), isNull);
      await screen.pressGroup('Placement');
      await screen.pressGroup('Placement');
      await screen.pull('hologram/foot', x: 80);
      final List<Object?> at =
          screen.value('anchor.position')! as List<Object?>;
      expect(at[0]! as num, greaterThan(100));
      expect(at[1], 70);
      expect(
        screen.written('hologram')!.place.x,
        closeTo(.5 + (at[0]! as num) - 100, 1e-9),
      );
      await screen.undo();
      expect(screen.value('anchor.position'), <Object?>[100, 70, -40]);
      // Somewhere else is another meadow.
      await screen.write('anchor.position', <Object?>[500, 70, -40]);
      expect(screen.written('hologram')!.place, const Vector3(.5, 1, .5));
    });

    test('turn it only where its display reads the angle', () async {
      final ScreenDriver screen = await _open();
      await screen.see();
      await screen.pressGroup('Rotation');
      expect(screen.thing('hologram/turn-yaw'), isNull);
      await screen.write('style.billboard', 'fixed');
      await screen.see();
      expect(screen.thing('hologram/turn-pitch'), isNotNull);
      final StageLines hand = screen.thing('hologram/turn-yaw')! as StageLines;
      // It looks to the south, the camera stands there.
      expect(hand.ends[5], greaterThan(hand.ends[2]));
    });

    test('show the boxes while their size is open', () async {
      final ScreenDriver screen = await _open();
      await screen.write('box.enabled', true);
      await screen.see();
      final int plates = screen.all('hologram/box-').length;
      expect(plates, isPositive);
      expect(screen.thing('hologram/click-0'), isNull);
      await screen.pressGroup('Hitbox');
      expect(screen.thing('hologram/click-0'), isNotNull);
      await screen.pull('hologram/click-width', x: 40);
      expect(screen.value('hitbox.width')! as num, greaterThan(1.2));
      await screen.press('One for every line');
      expect(screen.thing('hologram/click-1'), isNotNull);
      expect(screen.all('hologram/box-'), hasLength(plates));
    });
  });

  test('Simple hides what only Advanced has', () async {
    final ScreenDriver screen = await _open(mode: EditorMode.simple);
    for (final String group in const <String>[
      'Actions',
      'Hitbox',
      'Display refresh',
      'Visibility',
    ]) {
      expect(screen.shows(group), isFalse, reason: group);
    }
  });

  test('a menu names a key only where there is a keyboard', () async {
    final ScreenDriver phone = await _open(width: 390, touch: true);
    await phone.press('Properties');
    await phone.press('More, 1. Market');
    expect(phone.shows('Move down'), isTrue);
    expect(phone.shows('Alt+Down'), isFalse);

    final ScreenDriver desk = await _open();
    await desk.press('More, 1. Market');
    expect(desk.shows('Alt+Down'), isTrue);
  });

  test('on a phone the settings and the stage are two tabs', () async {
    final ScreenDriver screen = await _open(width: 390, touch: true);
    expect(screen.lines('hologram').first, 'Market');
    await screen.press('Properties');
    await screen.edit('Position X', '3');
    expect(screen.value('anchor.position'), <Object?>[3, 0, 0]);
    screen.page.mustBeSound();
  });
}
