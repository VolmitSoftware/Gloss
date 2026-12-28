/// The parts of the meadow that no document has: the wall, what everybody may
/// do, the containers and the effects.
library;

import 'dart:io';

import 'package:block_stage/block_stage.dart' show Bounds3, Vector3;
import 'package:gloss_editor/logic/behavior_triggers.dart';
import 'package:gloss_editor/logic/real_drop_selection.dart';
import 'package:gloss_editor/logic/world/config_defaults.dart';
import 'package:gloss_editor/model/model.dart';
import 'package:gloss_editor/world/world_items.dart';
import 'package:gloss_editor/world/world_run.dart';
import 'package:gloss_editor/world/world_wall.dart';
import 'package:test/test.dart';

import 'played.dart';

void main() {
  test('everyone may do what plugin.yml says', () {
    final String written = File('../../src/main/resources/plugin.yml')
        .readAsStringSync();
    final RegExp node = RegExp(
      r'^  (gloss\.[\w.]+):\n(?:    .*\n)*?    default: true',
      multiLine: true,
    );
    expect(
      node.allMatches(written).map((RegExpMatch it) => it.group(1)).toSet(),
      ConfigDefaults.everyone,
    );
  });

  group('the wall', () {
    const Vector3 eyes = Vector3(.5, 1.62, 5);

    test('should put what somebody has to break before his eyes', () {
      final WorldWall wall = WorldWall()
        ..build(
          const Vector3(.5, 0, -3.5),
          180,
          materials: <String>['diamond_ore'],
        );
      expect(wall.blocks, hasLength(9));
      expect(wall.blocks[(x: 0, y: 1, z: -4)], 'diamond_ore');
    });

    test('should find the block of a point on its surface', () {
      // The side that looks to him.
      const Vector3 side = Vector3(.4, 1.3, -3);
      expect(WorldWall.cellAt(side, eyes), (x: 0, y: 1, z: -4));
      expect(WorldWall.cellAt(side, eyes, before: true), (x: 0, y: 1, z: -3));
      // The ground.
      const Vector3 ground = Vector3(2.4, 0, 1.3);
      expect(WorldWall.cellAt(ground, eyes, before: true), (x: 2, y: 0, z: 1));
    });

    test('should not put a block into somebody or another block', () {
      final WorldWall wall = WorldWall();
      const Bounds3 body = Bounds3(Vector3(0, 0, 0), Vector3(.6, 1.8, .6));
      expect(wall.put((x: 0, y: 1, z: 0), 'stone', body: body), isFalse);
      expect(wall.put((x: 2, y: 0, z: 0), 'stone', body: body), isTrue);
      expect(wall.put((x: 2, y: 0, z: 0), 'dirt', body: body), isFalse);
      expect(wall.take((x: 2, y: 0, z: 0)), 'stone');
    });
  });

  group('containers', () {
    test('should stand there once for every card that is chosen', () {
      final Played played = Played(<(String, String, String)>[
        example('containerPreview', 'chest'),
        example('containerPreview', 'furnace'),
      ]);
      addTearDown(played.end);
      expect(played.run.containers.standing, hasLength(2));
      final Vector3 chest = played
          .run
          .containers
          .standing[played.named('containerPreview', 'chest').id]!
          .place
          .feet;
      expect((chest - played.run.places.start).length, greaterThan(5));
    });
  });

  group('effects of actions', () {
    Played doing(String actions) {
      final Played played = Played(<(String, String, String)>[
        (
          'behavior',
          'does',
          '{"schemaVersion":2,"revision":1,"enabled":true,"on":[{"trigger":'
              '"command","name":"go","do":[$actions]}]}',
        ),
      ]);
      addTearDown(played.end);
      played.run.say('/go');
      return played;
    }

    test('should give and take items, and stop when too few are there', () {
      final Played played = doing(
        '{"type":"give","item":{"item":"minecraft:emerald"},"amount":"3"},'
        '{"type":"take","item":{"item":"minecraft:emerald"},"amount":"5",'
        '"denyMessage":"too poor"},{"type":"message","message":"never"}',
      );
      expect(played.run.items.countOf('emerald'), 3);
      expect(played.chat, contains('too poor'));
      expect(played.chat, isNot(contains('never')));
    });

    test('should glow for its time', () {
      final Played played = doing(
        '{"type":"glow","color":"red","ticks":20,"purpose":"a"}',
      );
      expect(played.run.effects.glowOf('player', played.run.now), 0xFF5555);
      played.step(21);
      expect(played.run.effects.glowOf('player', played.run.now), isNull);
    });

    test('should fade to another time of day', () {
      final Played played = doing(
        '{"type":"sky","purpose":"a","time":"18000","fadeTicks":20}',
      );
      played.step(40);
      expect(played.run.effects.timeAt(6000, played.run.now), 18000);
    });
  });

  test('drops have no look in a world that the file leaves out', () {
    final GlossRealDropSettingsDoc doc = decodeGlossRealDropSettingsDoc(
      example('realDrops', 'default').$3,
    );
    bool has(String world) =>
        dropLook(doc, stackNamed('diamond'), world: world, isInWater: false) !=
        null;
    expect(has('world'), isTrue);
    doc.presentation.filters.disabledWorlds.add('world');
    expect(has('world'), isFalse);
  });

  test('a trigger that is run by hand has everything it could tell', () {
    final BehaviorEvent event = BehaviorEvent.sampleOf(
      GlossBehaviorEntry(
        trigger: 'region_enter',
        region: 'spawn',
        actions: const <Map<String, Object?>>[],
      ),
      'world',
    );
    expect(event.trigger, 'region_enter');
    expect(event.args.values, contains('spawn'));
  });
}
