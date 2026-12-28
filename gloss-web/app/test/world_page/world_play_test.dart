/// What the pointer and the keys do in the meadow, with the bodies and blocks
/// of the game.
library;

import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart' show BoxKey;
import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart' show HudSpot;
import 'package:gloss_editor/stage/hud/parts/chat.dart' show HudSuggestion;
import 'package:gloss_editor/stage/hud/stage_event.dart' show WorldEvent;
import 'package:gloss_editor/world/example_set.dart';
import 'package:gloss_editor/world/world_containers.dart';
import 'package:gloss_editor/world/world_hud.dart';
import 'package:gloss_editor/world/world_run.dart';
import 'package:test/test.dart';

import 'played.dart' show example;
import 'played_world.dart';

void main() {
  late PlayedWorld world;
  Future<PlayedWorld> open(Iterable<ExampleDocument> documents) async {
    world = await PlayedWorld.open(documents);
    addTearDown(world.end);
    return world;
  }

  group('a press', () {
    test(
      'should go to the pig and hit it, with the names of the hit',
      () async {
        await open(<ExampleDocument>[example('damageIndicators', 'default')]);
        world.run.lookAt(world.run.cast.mobs.first.home);
        await world.step(20);
        await world.pressOn('pig');
        List<StageThing> numbers = const <StageThing>[];
        for (int tick = 0; tick < 100 && numbers.isEmpty; tick++) {
          await world.step();
          numbers = world.all('number-');
        }
        expect(world.named, isEmpty);
        final String said = numbers
            .whereType<WorldText>()
            .expand((WorldText it) => it.rows)
            .expand((List<TextRun> it) => it)
            .map((TextRun it) => it.text)
            .join();
        expect(said, contains('Entity Attack'));
        expect(said, isNot(contains('{')));
      },
    );

    test('should turn the page of a hologram and name it', () async {
      await open(<ExampleDocument>[example('hologram', 'showcase')]);
      final Iterable<String> before = world.all('').map(_said).toList();
      await world.pressAt(world.width / 2, world.height / 2);
      await world.step(5);
      expect(world.named, <String>['showcase']);
      expect(world.opened, isEmpty);
      expect(world.all('').map(_said), isNot(before));
      expect(world.all('').map(_said).join(), contains('Second page'));
    });

    test('should open the document with the second of two', () async {
      await open(<ExampleDocument>[example('hologram', 'showcase')]);
      for (int at = 0; at < 2; at++) {
        await world.pressAt(world.width / 2, world.height / 2);
      }
      expect(world.opened, <String>['showcase']);
    });

    test('should take a slot, and throw what is in the one it has', () async {
      await open(ExampleSet.documents);
      final int before = world.run.items.hotbar[1]!.amount;
      await world.pressSpot(const HotbarSlot(1));
      expect(world.run.items.slot, 1);
      await world.pressSpot(const HotbarSlot(1));
      expect(world.run.items.hotbar[1]!.amount, before - 1);
    });
  });

  test('a second tap of a finger closes the player list again', () async {
    await open(ExampleSet.documents);
    world.play.hud.isTouched = true;
    await world.step(2);
    final HudSpot key = world.sheet.spots.lastWhere(
      (HudSpot it) => it.id == TouchKey.players,
    );
    for (final bool open in <bool>[true, false]) {
      await world.pressAt(
        (key.x + key.width / 2) * world.gui,
        (key.y + key.height - 4) * world.gui,
      );
      expect(world.run.showsTab, open);
    }
  });

  test('Open turns to where nothing is before the menu', () async {
    await open(<ExampleDocument>[example('menu', 'catalog')]);
    final Vector3 feet = world.run.walk.feet;
    final double ahead = world.run.walk.eye.yaw;
    final Vector3 way = world.run.walk.eye.forward;
    for (int x = -2; x <= 2; x++) {
      for (int y = 0; y <= 3; y++) {
        world.run.wall.put(
          (
            x: (feet.x + way.x * 2).floor() + x,
            y: y,
            z: (feet.z + way.z * 2).floor(),
          ),
          'minecraft:stone',
          body: Bounds3(feet, feet),
        );
      }
    }
    world.run.walk.stand(feet, yaw: ahead, pitch: 40);
    world.play.help(world.run.sight.all.first);
    await world.step(20);
    expect(world.run.walk.eye.yaw, isNot(ahead));
    expect(world.run.walk.eye.pitch, closeTo(0, 1));
    expect(world.run.menus.own.id, 'catalog');
  });

  test('a tag that asks for a permission is on whoever has it', () async {
    await open(<ExampleDocument>[example('nametag', 'default')]);
    await world.step(2);
    expect(world.run.sight.nametags['morgan']?.runtimeId, 'default');
    expect(world.run.sight.nametags['alex'], isNull);
  });

  test('a world that stands takes him where an action sends him', () async {
    ExampleDocument sends(String world, String when) => (
      'behavior',
      world,
      '{"schemaVersion":2,"revision":1,"enabled":true,"on":[{$when,'
          '"do":[{"type":"teleport","world":"minecraft:$world",'
          '"x":4.5,"y":64,"z":2.5,"yaw":0,"pitch":0}]}]}',
    );
    await open(<ExampleDocument>[
      sends('the_nether', '"trigger":"command","name":"away"'),
      sends('overworld', '"trigger":"world_change"'),
    ]);
    world.play.session.playback.pause();
    world.run.say('/away');
    await world.look();
    await world.look();
    // The way back waits until time goes on.
    expect(world.run.viewer.world, 'world_nether');
    expect(world.run.walk.feet.x, closeTo(4.5, 1e-9));
  });

  group('a boss bar', () {
    ExampleDocument bar(List<String> flags, {bool automatic = true}) => (
      'surface',
      'boss',
      jsonEncode(<String, Object?>{
        'schemaVersion': 1,
        'revision': 1,
        'surface': 'bossbar',
        'automatic': automatic,
        'select': <String, Object?>{'when': 'viewer.level < 40'},
        'presentation': <String, Object?>{
          'title': 'Boss',
          'ttlTicks': 60,
          'flags': flags,
        },
      }),
    );
    double dark() => world.play.world.sky.darkened;

    test(
      'should darken the world in 20 ticks and give it back in 80',
      () async {
        await open(<ExampleDocument>[
          bar(<String>['darken_sky']),
        ]);
        await world.step(9);
        expect(dark(), closeTo(.45, .051));
        await world.step(20);
        expect(dark(), 1);
        expect(world.play.world.sky.nearFog, isFalse);
        world.play.session.sample.level = 50;
        await world.step();
        await world.step(39);
        expect(dark(), closeTo(.5, .03));
        await world.step(45);
        expect(dark(), 0);
      },
    );

    test('should bring its fog and take it away at once', () async {
      await open(<ExampleDocument>[
        bar(<String>['create_fog']),
      ]);
      await world.step();
      expect(world.play.world.sky.nearFog, isTrue);
      expect(dark(), 0);
      world.play.session.sample.level = 50;
      await world.step();
      expect(world.play.world.sky.nearFog, isFalse);
    });

    test('should do both for its time when it is sent', () async {
      await open(<ExampleDocument>[
        bar(<String>['darken_sky', 'create_fog'], automatic: false),
      ]);
      await world.step(5);
      expect(dark(), 0);
      world.run.send('boss', world.run.now);
      await world.step();
      await world.step(29);
      expect(dark(), 1);
      expect(world.play.world.sky.nearFog, isTrue);
      await world.step(30);
      await world.step(10);
      expect(dark(), closeTo(.87, .03));
      expect(world.play.world.sky.nearFog, isFalse);
    });

    test('should leave the light of the rain as it is', () async {
      await open(<ExampleDocument>[
        bar(<String>['play_boss_music']),
      ]);
      world.run.effects.answer(
        const WorldEvent(<String, Object?>{
          'type': 'sky',
          'purpose': 'mood',
          'weather': 'rain',
        }),
        world.run.now,
        scope: world.run.viewer.condition(),
        items: world.run.items,
        at: Vector3.zero,
        time: 6000,
        tell: (String _) {},
      );
      await world.step();
      expect(dark(), .6);
    });
  });

  test('a finger has 44 pixels for the keys and the row of slots', () async {
    await open(ExampleSet.documents);
    world.play.hud.isTouched = true;
    await world.step(2);
    HudSpot of(Object id) =>
        world.sheet.spots.lastWhere((HudSpot it) => it.id == id);
    for (final TouchKey key in TouchKey.values) {
      expect(of(key).width * world.gui, greaterThanOrEqualTo(44));
      expect(of(key).height * world.gui, greaterThanOrEqualTo(44));
    }
    for (int at = 0; at < 9; at++) {
      expect(of(HotbarSlot(at)).height * world.gui, 44);
    }
    expect(of(const HotbarSlot(0)).width * world.gui, 44);
    expect(of(const HotbarSlot(8)).width * world.gui, 44);
  });

  test('the player looks at the card that he opened', () async {
    await open(ExampleSet.documents);
    final String id = world.reading('containerPreview', 'chest').id;
    final WorldContainer chest = world.run.containers.standing[id]!;
    await world.pressIn(chest.place.middle);
    await world.step(80);
    expect(world.named, <String>['chest']);
    expect(chest.run.isOpen, isTrue);
    expect(chest.run.slotAt(world.play.hand.aim!), isNotNull);
  });

  test('a panel that follows the player goes along with him', () async {
    final ExampleDocument panel = example('panel', 'garden-demo');
    await open(<ExampleDocument>[
      example('menu', 'panel-showcase'),
      (
        panel.$1,
        panel.$2,
        panel.$3.replaceFirst('"mode": "none"', '"mode": "player"'),
      ),
    ]);
    Vector3 heading() => world
        .all('panel-')
        .whereType<WorldText>()
        .firstWhere((WorldText it) => _said(it) == 'Garden kiosk')
        .place;
    final Vector3 before = heading(), feet = world.run.walk.feet;
    world.run.walk.stand(feet + const Vector3(5, 0, 2));
    await world.step();
    expect((heading() - before - const Vector3(5, 0, 2)).length, lessThan(.01));
  });

  group('the keys', () {
    setUp(() => open(ExampleSet.documents));

    test('should take a slot and throw one', () async {
      expect(world.letter('3'), isTrue);
      final int before = world.run.items.held!.amount;
      expect(world.letter('q'), isTrue);
      expect(world.run.items.held!.amount, before - 1);
    });

    test('should write in the chat before its field has the keys', () async {
      for (final String letter in '/show'.split('')) {
        world.letter(letter);
      }
      await world.look();
      expect(world.play.room.typed?.text, '/show');
      expect(world.play.hud.suggestions, <String>['/showcase']);
      expect(
        world.sheet.spots.map((HudSpot it) => it.id),
        contains(const HudSuggestion('/showcase')),
      );
    });

    test('should close one thing after the other', () async {
      world.run.say('/showcase');
      world.letter('t');
      expect(world.play.room.open, isTrue);
      expect(world.key(BoxKey.escape), isTrue);
      expect(world.play.room.open, isFalse);
      expect(world.run.menus.own.isOpen, isTrue);
      expect(world.key(BoxKey.escape), isTrue);
      expect(world.run.menus.own.isOpen, isFalse);
      // The Tab key leads out of the picture again after one more.
      expect(world.key(BoxKey.escape), isTrue);
      expect(world.key(BoxKey.escape), isFalse);
    });

    test('should leave the keys of the stage alone', () {
      expect(world.letter('k'), isFalse);
      expect(world.letter('f'), isFalse);
      expect(world.letter('x'), isTrue);
    });
  });
}

String _said(StageThing thing) => thing is WorldText
    ? thing.rows
          .map((List<TextRun> it) => it.map((TextRun it) => it.text).join())
          .join('|')
    : '';
