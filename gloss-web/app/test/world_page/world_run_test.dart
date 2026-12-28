/// What a player does in the meadow, and what the documents do about it.
library;

import 'package:block_stage/block_stage.dart' show Vector3, WalkInput;
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/state/document_reading.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/world/example_set.dart';
import 'package:gloss_editor/world/world_items.dart';
import 'package:gloss_editor/world/world_run.dart';
import 'package:gloss_editor/world/world_sight.dart';
import 'package:gloss_editor/world/world_wall.dart';
import 'package:test/test.dart';

import 'played.dart';

/// A behavior that sends the player to another place when somebody writes
/// /[name], or when [trigger] happens.
ExampleDocument _sends(String world, String name, {String? trigger}) => (
  'behavior',
  name,
  '{"schemaVersion":2,"revision":1,"enabled":true,"on":['
      '{"trigger":${trigger == null ? '"command","name":"$name"' : '"$trigger"'},'
      '"do":[{"type":"teleport","world":"minecraft:$world",'
      '"x":12.5,"y":64,"z":-7.5,"yaw":90,"pitch":15}]}]}',
);

void main() {
  Played of(Iterable<ExampleDocument> documents) {
    final Played played = Played(documents);
    addTearDown(played.end);
    return played;
  }

  group('coming in', () {
    test('should tell who came and stand at the start', () {
      final Played played = of(ExampleSet.documents);
      expect(played.chat.first, contains(played.session.sample.name));
      expect(played.run.sight.holograms, isNotEmpty);
      expect(played.run.walk.feet, played.run.places.start);
    });

    test('should run what waits for it, after its delay', () {
      final Played played = of(<ExampleDocument>[
        example('behavior', 'welcome'),
      ]);
      expect(played.chat, hasLength(1));
      played.step(39);
      expect(played.chat, hasLength(1));
      played.step(2);
      expect(played.chat.last, startsWith('Welcome'));
    });

    test('should be as at the first time after coming in again', () {
      final Played played = of(<ExampleDocument>[
        tells('join', 'hello'),
        example('damageIndicators', 'default'),
      ]);
      played.run.hit('pig');
      played.step(60);
      played.run.join(isFirst: false);
      expect(played.chat.where((String it) => it == 'hello'), hasLength(1));
      expect(played.run.fight.numbers, isEmpty);
      expect(played.run.walk.feet, played.run.places.start);
    });
  });

  group('hitting', () {
    test('should walk to a creature that is out of reach first', () {
      final Played played = of(<ExampleDocument>[
        example('damageIndicators', 'default'),
        tells('damage', 'hit {{ args.amount }}'),
      ]);
      played.step(5);
      expect(played.run.hit('pig'), isTrue);
      played.step(2);
      expect(played.run.fight.numbers, isEmpty);
      played.step(80);
      expect(played.chat.last, startsWith('hit 3'));
      final Vector3 pig = played.run.cast.mobs
          .firstWhere((it) => it.key == 'pig')
          .at(played.run.now, played.run.walk.feet)
          .feet;
      expect((pig - played.run.walk.feet).length, lessThan(3.6));
    });

    test('should show the number once its sample is over', () {
      final Played played = of(<ExampleDocument>[
        example('damageIndicators', 'default'),
      ]);
      played.run.isBound = false;
      played.step();
      played.run.hit('pig');
      played.step(8);
      expect(played.run.fight.numbers, isNotEmpty);
    });

    test('should end with a kill and what it leaves', () {
      final Played played = of(<ExampleDocument>[
        tells('kill', 'down'),
        tells('pickup', 'took {{ args.material }}', name: 'takes'),
      ]);
      played.run.isBound = false;
      for (int at = 0; at < 4; at++) {
        played.run.hit('pig');
        played.step(12);
      }
      expect(played.chat, contains('down'));
      final LyingItem left = played.run.items.lying.last;
      expect(left.stack.material, 'porkchop');
      played.step(20);
      played.run.walk.stand(left.placeAt(played.run.now));
      played.step(3);
      expect(played.chat.last, 'took minecraft:porkchop');
      expect(played.run.items.countOf('porkchop'), 1);
    });

    test('should not hit what is neither a creature nor a player', () {
      expect(of(ExampleSet.documents).run.hit('hologram'), isFalse);
    });
  });

  group('items and blocks', () {
    test('should throw one of the stack and take it back', () {
      final Played played = of(<ExampleDocument>[
        tells('drop', 'threw {{ args.material }}'),
      ]);
      played.run.items.slot = 1;
      played.run.throwItem();
      expect(played.chat.last, 'threw minecraft:diamond');
      expect(played.run.items.held!.amount, 7);
      final LyingItem thrown = played.run.items.lying.last;
      played.run.walk.stand(thrown.placeAt(played.run.now + 40));
      played.step(38);
      expect(played.run.items.held!.amount, 7);
      played.step(4);
      expect(played.run.items.held!.amount, 8);
    });

    test('should break the block that a behavior asks for', () {
      final Played played = of(<ExampleDocument>[
        tells(
          'block_break',
          'broke {{ args.block }}',
          more: '"material":"minecraft:diamond_ore"',
        ),
      ]);
      final BlockCell ore = played.run.wall.blocks.entries
          .firstWhere((it) => it.value == 'diamond_ore')
          .key;
      played.run.isBound = false;
      played.run.breakBlock(ore);
      expect(played.run.wall.blocks, isNot(contains(ore)));
      expect(played.chat.last, 'broke minecraft:diamond_ore');
      expect(played.run.items.lying.last.stack.material, 'diamond_ore');
    });

    test('should put the block in the hand where nothing stands', () {
      final Played played = of(<ExampleDocument>[
        tells('block_place', 'put {{ args.block }}'),
      ]);
      played.run.isBound = false;
      const BlockCell free = (x: 20, y: 0, z: 20);
      expect(played.run.placeBlock(free), isFalse, reason: 'a sword');
      played.run.items.slot = 2;
      expect(played.run.placeBlock(free), isTrue);
      expect(played.run.wall.blocks[free], 'cobblestone');
      expect(played.run.items.held!.amount, 31);
      expect(played.chat.last, 'put minecraft:cobblestone');
      played.run.placeBlock(free);
      expect(played.run.items.held!.amount, 31, reason: 'one stands there');
    });
  });

  group('words', () {
    test('should start the behavior of a command with its arguments', () {
      final Played played = of(<ExampleDocument>[
        tells('command', 'to {{ args.to }}', more: '"name":"warp"'),
      ]);
      expect(played.run.commands, contains('/warp'));
      played.run.say('/warp to=spawn');
      expect(played.chat.last, 'to spawn');
    });

    test('should open a menu and a chest by their names', () {
      final Played played = of(<ExampleDocument>[
        example('menu', 'catalog'),
        example('inventory', 'showcase'),
        tells('menu_open', 'menu {{ args.menu }}'),
      ]);
      played.run.say('/catalog');
      expect(played.run.menus.own.id, 'catalog');
      expect(played.chat.last, 'menu catalog');
      played.run.say('/showcase');
      expect(played.run.chest, isNotNull);
      expect(played.run.closeTop(), isTrue);
      expect(played.run.chest, isNull);
      expect(played.run.closeTop(), isTrue);
      expect(played.run.menus.own.isOpen, isFalse);
      expect(played.run.closeTop(), isFalse);
    });

    test('should answer an unknown command as the game does', () {
      final Played played = of(<ExampleDocument>[tells('join', 'hello')]);
      played.run.say('/nothing here');
      expect(played.chat.last, 'nothing here<--[HERE]');
    });

    test('should let a behavior hear what the player says', () {
      final Played played = of(<ExampleDocument>[
        tells('chat', 'heard {{ args.message }}'),
      ]);
      played.run.say('good morning');
      expect(played.chat, contains('heard good morning'));
    });

    test('should let somebody speak every eight seconds', () {
      final Played played = of(<ExampleDocument>[
        example('bubbleStyle', 'default'),
      ]);
      final int before = played.chat.length;
      played.step(161);
      expect(played.chat.length, before + 1);
      final DocumentReading style = played.run.sight.bubbles['alex']!;
      expect(
        played.run.talk.over('alex', style, played.run.clock.ms),
        isNotNull,
      );
    });
  });

  group('surfaces', () {
    const String hurt = '''
{"schemaVersion":1,"revision":1,"surface":"title","automatic":false,
 "select":{"when":"true"},"on":[{"trigger":"damage"}],
 "presentation":{"title":"Ouch","fadeInTicks":0,"stayTicks":20,"fadeOutTicks":0}}''';

    test('should send one for the trigger it listens to', () {
      final Played played = of(const <ExampleDocument>[
        ('surface', 'hurt', hurt),
      ]);
      played.run.isBound = false;
      played.step();
      expect(played.run.live.titleAt(played.run.now), isNull);
      played.run.hit('pig');
      played.step(2);
      expect(played.run.live.titleAt(played.run.now)!.title.plain, 'Ouch');
      expect(played.run.sentTo('title'), isNotNull);
      played.step(30);
      expect(played.run.sentTo('title'), isNull);
    });

    test('should send the automatic title once for each of its texts', () {
      final Played played = of(<ExampleDocument>[example('surface', 'title')]);
      played.step(2);
      expect(played.run.live.titleAt(played.run.now), isNotNull);
      played.step(400);
      expect(played.run.live.titleAt(played.run.now), isNull);
    });
  });

  group('places', () {
    test('should tell of another world and lay it out anew', () {
      final Played played = of(<ExampleDocument>[
        tells('world_change', 'from {{ args.from }} to {{ args.to }}'),
        example('hologram', 'showcase'),
      ]);
      played.session.sample.world = 'world_nether';
      expect(played.chat.last, 'from world to world_nether');
      final Sighting away =
          played.run.sight[played.named('hologram', 'showcase').id]!;
      expect(away.state, SightState.hidden);
      expect(away.remedy, isA<TravelRemedy>());
      expect(played.run.act(away), isTrue);
      expect(played.session.sample.world, 'world');
      expect(played.run.sight.holograms, isNotEmpty);
    });

    test('should take the player where an action sends him', () {
      final Played played = of(<ExampleDocument>[
        _sends('overworld', 'away'),
        tells('world_change', 'from {{ args.from }} to {{ args.to }}'),
        example('hologram', 'showcase'),
      ]);
      played.run.say('/away');
      played.step(2);
      final Vector3 feet = played.run.places.toServer(played.run.walk.feet);
      expect((feet.x, feet.z), (12.5, -7.5));
      expect(played.run.walk.feet.y, greaterThanOrEqualTo(-1e-6));
      expect(played.run.walk.eye.yaw, closeTo(90, 1e-9));
      expect(played.run.walk.eye.pitch, closeTo(15, 1e-9));
      expect(played.chat, isNot(contains(startsWith('teleport'))));
      expect(played.chat, isNot(contains(startsWith('from'))));
    });

    test('should tell of the world that an action sends him to', () {
      final Played played = of(<ExampleDocument>[
        _sends('the_nether', 'away'),
        // It would go on forever within one tick.
        _sends('overworld', 'back', trigger: 'world_change'),
        tells('world_change', 'from {{ args.from }} to {{ args.to }}'),
      ]);
      played.run.say('/away');
      played.step();
      expect(played.session.sample.world, 'world_nether');
      expect(played.chat.last, 'from world to world_nether');
      expect(
        played.run.places.toServer(played.run.walk.feet).x,
        closeTo(12.5, 1e-9),
      );
      played.step();
      expect(played.session.sample.world, 'world');
      expect(played.chat.last, 'from world_nether to world');
    });

    test('should close what a teleport closes', () {
      final Played played = of(<ExampleDocument>[
        _sends('overworld', 'away'),
        _sends('the_nether', 'leave'),
        for (final bool closes in <bool>[true, false]) ...<ExampleDocument>[
          (
            'menu',
            'menu-$closes',
            '{"offset":[0,0,3],"lockPosition":true,'
                '"closeOnTeleport":$closes,"components":[]}',
          ),
          changed(
            example('inventory', 'showcase'),
            'chest-$closes',
            <String, Object?>{'closeOnTeleport': closes},
          ),
        ],
      ]);
      void go(String open, String command) {
        played.run
          ..say('/$open')
          ..say('/$command');
        played.step();
      }

      go('menu-true', 'away');
      expect(played.run.menus.own.id, isNull);
      go('menu-false', 'away');
      expect(played.run.menus.own.id, 'menu-false');
      go('menu-false', 'leave');
      expect(played.run.menus.own.id, isNull);
      go('chest-true', 'away');
      expect(played.run.chest, isNull);
      go('chest-false', 'away');
      expect(played.run.chest?.isOpen, isTrue);
    });

    test('should notice the way into a region and out of it', () {
      final Played played = of(<ExampleDocument>[
        tells('region_enter', 'in', more: '"region":"spawn"'),
        tells('region_leave', 'out', more: '"region":"spawn"', name: 'leaves'),
      ]);
      played.step();
      expect(played.chat, isNot(contains('in')));
      played.run.walk.stand(played.run.cast.regions.single.middle);
      played.step();
      expect(played.chat.last, 'in');
      played.run.walk.input = const WalkInput(forward: 1);
      played.step(30);
      expect(played.chat.last, 'out');
    });

    test('should leave the ground where it is while a place is edited', () {
      final Played played = of(<ExampleDocument>[
        example('hologram', 'showcase'),
        example('marker', 'garden'),
      ]);
      final String id = played.named('hologram', 'showcase').id;
      final Vector3 before = played.run.places.standing[id]!;
      played.store.openDocument(id);
      final List<double> at = played.store.hologramDoc!.anchor.position;
      played.open.document.write(const JsonPath('anchor.position'), <double>[
        at[0] + 2,
        at[1],
        at[2],
      ], step: 'Position');
      final Vector3 after = played.run.places.standing[id]!;
      expect(after.x - before.x, closeTo(2, 1e-9));
      expect(after.z, before.z);
    });
  });

  group('the one press that helps', () {
    test('should switch a document on again, one step of undo', () {
      final Played played = of(<ExampleDocument>[
        changed(example('hologram', 'showcase'), 'off', <String, Object?>{
          'show': false,
        }),
      ]);
      final String id = played.named('hologram', 'off').id;
      final Sighting off = played.run.sight[id]!;
      expect(off.state, SightState.hidden);
      expect(off.remedy, isA<DocumentRemedy>());
      played.run.act(off);
      expect(played.run.sight[id]!.state, SightState.shown);
      played.store.performUndo();
      expect(played.run.sight[id]!.state, SightState.hidden);
    });

    test('should change the sample until the condition holds', () {
      final Played played = of(<ExampleDocument>[
        changed(example('hologram', 'showcase'), 'far', <String, Object?>{
          'show': 'viewer.level >= 40',
        }),
      ]);
      final String id = played.named('hologram', 'far').id;
      expect(played.run.sight[id]!.remedy, isA<SampleRemedy>());
      played.run.act(played.run.sight[id]!);
      expect(played.session.sample.level, 40);
      expect(played.run.sight[id]!.state, SightState.shown);
    });
  });
}
