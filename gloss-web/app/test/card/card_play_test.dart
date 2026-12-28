/// Play of a container card: the container in the world, the card before the
/// eyes, and what a press on either does.
library;

import 'package:block_stage/block_stage.dart' hide StageFrame;
import 'package:gloss_editor/kinds/container_preview/card_play.dart';
import 'package:gloss_editor/logic/preview_sim.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../containers/containers_screen.dart' as containers show openKind;
import '../support/screen_driver.dart';
import '../world/world_reading.dart';

const Map<String, Object?> _card = <String, Object?>{
  'match': <String, Object?>{
    'blocks': <String>['BARREL'],
  },
  'elements': <Object?>[
    <String, Object?>{
      'type': 'panel',
      'x': 0,
      'y': 0,
      'width': 80,
      'height': 60,
      'color': '#FF336699',
    },
    <String, Object?>{
      'type': 'slot',
      'x': 'i * 20 - 20',
      'y': 0,
      'size': 18,
      'index': 'i',
      'repeat': <String, Object?>{'count': 3},
    },
  ],
};

const Map<String, Object?> _furnace = <String, Object?>{
  'match': <String, Object?>{
    'blocks': <String>['FURNACE'],
  },
  'elements': <Object?>[
    <String, Object?>{
      'type': 'label',
      'x': 0,
      'y': 0,
      'text': "lit ? 'Lit' : 'Out'",
    },
  ],
};

const Map<String, Object?> _locked = <String, Object?>{
  'match': <String, Object?>{'special': 'locked'},
  'elements': <Object?>[
    <String, Object?>{'type': 'label', 'x': 0, 'y': 0, 'text': "'No entry'"},
  ],
};

Future<ScreenDriver> _open(
  Object json, {
  Map<String, Object> others = const <String, Object>{},
}) async {
  final ScreenDriver screen = await containers.openKind(
    WorkspaceDocKind.containerPreview,
    json: json,
    others: <String, (WorkspaceDocKind, Object)>{
      for (final MapEntry<String, Object> other in others.entries)
        other.key: (WorkspaceDocKind.containerPreview, other.value),
    },
  );
  await screen.press('Play');
  await screen.see(width: 960, height: 640);
  await screen.ticks(0);
  return screen;
}

const Vector3 _middle = Vector3(.5, .5, .5);

Map<int, SimSlotItem> _inside(ScreenDriver screen) => <int, SimSlotItem>{
  for (final SimSlotItem item
      in screen.session.open!.store.previewSim.sim.slotItems)
    item.slot: item,
};

void main() {
  test('it is seen from the eyes of a player three blocks before it', () async {
    final ScreenDriver screen = await _open(_card);
    final Eye eye = screen.world.eye;
    expect((eye.place - _middle).length, closeTo(3.2, .1));
    expect(eye.place.y, closeTo(1.62, .1));
    expect(screen.figure('card/container')!.parts.single.name, 'barrel');
    // The card hangs one and a half blocks before him, on the look.
    final WorldText plate = screen.written('card/0')!;
    expect((plate.anchor! - eye.place).length, closeTo(1.5, .01));
    expect(
      (plate.anchor! - eye.place).normalized.dot(eye.forward),
      closeTo(1, 1e-4),
    );
  });

  test('a lit furnace burns, and its card goes with the simulation', () async {
    final ScreenDriver screen = await _open(_furnace);
    expect(screen.figure('card/container')!.parts.single.name, 'furnace_on');
    expect(screen.thing('card/container/smoke'), isA<ParticleSource>());
    expect(screen.thing('card/container/flame'), isA<ParticleSource>());
    expect(screen.lines('card/0'), <String>['Lit']);
    screen.page.run(() {
      final PreviewSim sim = screen.session.open!.store.previewSim.sim;
      sim.overrides['lit'] = false;
      screen.session.open!.store.previewSim.step(1);
    });
    await screen.settle();
    expect(screen.figure('card/container')!.parts.single.name, 'furnace');
    expect(screen.thing('card/container/flame'), isNull);
    expect(screen.lines('card/0'), <String>['Out']);
  });

  test('who looks beside the container sees no card', () async {
    final ScreenDriver screen = await _open(_card);
    await screen.press('Player');
    await screen.see(width: 960, height: 640);
    expect(screen.thing('card/0'), isNotNull);
    screen.page.run(() {
      screen.world.turnBy(40, 0);
      screen.world.rig.advance(1);
    });
    await screen.see(width: 960, height: 640);
    await screen.ticks(1);
    expect(screen.thing('card/0'), isNull);
    expect(screen.thing('card/container'), isNotNull);
  });

  test('a press opens it, and everything falls in anew', () async {
    final ScreenDriver screen = await _open(_card);
    expect(_inside(screen).keys, <int>[0, 1, 2]);
    // Below the card, on the front of the block.
    await screen.pressAt(480, 430);
    expect(_inside(screen), isEmpty);
    expect(screen.figure('card/container')!.parts.single.name, 'barrel_open');
    await screen.ticks(5);
    expect(screen.all('card/fall'), hasLength(1));
    expect(screen.thing('sound/waves'), isNotNull);
    await screen.ticks(30);
    expect(_inside(screen).keys, <int>[0, 1, 2]);
    expect(screen.all('card/fall'), isEmpty);
    expect(screen.thing('sound/waves'), isNull);
    await screen.pressAt(480, 430);
    expect(screen.figure('card/container')!.parts.single.name, 'barrel');
  });

  test('the lid of a chest goes up and down in half a second', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      ..._card,
      'match': <String, Object?>{
        'blocks': <String>['CHEST'],
      },
    });
    Matrix4 lid() => screen
        .figure('card/container')!
        .parts
        .firstWhere((FigurePart part) => part.name == 'lid')
        .matrix;
    final Matrix4 shut = lid();
    await screen.pressAt(480, 430);
    await screen.ticks(5);
    final Matrix4 half = lid();
    await screen.ticks(5);
    final Matrix4 up = lid();
    await screen.ticks(40);
    expect(lid(), up);
    expect(half, isNot(up));
    await screen.pressAt(480, 430);
    await screen.ticks(5);
    expect(lid(), isNot(shut));
    expect(lid(), isNot(up));
    await screen.ticks(5);
    expect(lid(), shut);
  });

  test(
    'a press on a slot takes the stack, the next one puts it back',
    () async {
      final ScreenDriver screen = await _open(_card);
      final SimSlotItem stone = _inside(screen)[1]!;
      await screen.pressAt(480, 320);
      expect(_inside(screen).containsKey(1), isFalse);
      expect(screen.thing('card/slot-2'), isNull);
      await screen.pressAt(480, 320, second: true);
      expect(_inside(screen)[1]!.material, stone.material);
      expect(_inside(screen)[1]!.count, 1);
      await screen.pressAt(480, 320);
      expect(_inside(screen).containsKey(1), isFalse);
    },
  );

  test('a container that does not open has the card for that', () async {
    final ScreenDriver screen = await _open(
      _card,
      others: <String, Object>{'locked': _locked},
    );
    await screen.own(CardPlay.locked, true);
    expect(screen.lines('card/0'), <String>['No entry']);
    await screen.pressAt(480, 430);
    expect(_inside(screen).keys, <int>[0, 1, 2]);
  });

  test('another card that wins is named, with a way to it', () async {
    final ScreenDriver screen = await _open(
      _card,
      others: <String, Object>{
        'better': <String, Object?>{
          ..._card,
          'match': <String, Object?>{
            'blocks': <String>['BARREL'],
            'priority': 7,
          },
        },
      },
    );
    screen.expectText('better wins for this container');
    await screen.press('Open better');
    expect(screen.session.open!.workspace.active!.runtimeId, 'better');
  });

  test('its corner is the scale, in one step', () async {
    final ScreenDriver screen = await _open(_card);
    Future<void> does(void Function(StageInput input) what) async {
      screen.page.run(() => what(screen.input('Container preview in game')));
      await screen.settle();
    }

    await does((StageInput it) => it.onHover!(const StagePoint(560, 260)));
    final Drawn corner =
        screen.world.seen!.find('card/corner') ?? (await _again(screen))!;
    final ScreenPoint from = corner.corners!.first;
    await does((StageInput it) => it.onPress!(StagePoint(from.x, from.y)));
    await does(
      (StageInput it) => it.onMove!(StagePoint(from.x + 60, from.y - 45)),
    );
    await does(
      (StageInput it) => it.onRelease!(StagePoint(from.x + 60, from.y - 45)),
    );
    expect(screen.value('scale')! as num, greaterThan(.65));
    expect(screen.session.open!.store.undo.undoDepth, 1);
  });

  test('nothing of all this is written', () async {
    final ScreenDriver screen = await _open(_card);
    await screen.pressAt(480, 430);
    await screen.ticks(40);
    await screen.pressAt(480, 320);
    expect(screen.session.open!.store.canUndo, isFalse);
  });
}

Future<Drawn?> _again(ScreenDriver screen) async {
  await screen.see(width: 960, height: 640);
  return screen.world.seen!.find('card/corner');
}
