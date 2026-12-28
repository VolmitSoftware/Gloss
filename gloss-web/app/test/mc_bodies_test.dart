/// Bodies of players and mobs from boxes, as the client builds them.
library;

import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/mc/rigs/mc_mob_rigs.dart';
import 'package:gloss_editor/mc/rigs/mc_player_rig.dart';
import 'package:gloss_editor/mc/rigs/mc_poses.dart';
import 'package:gloss_editor/mc/rigs/mc_rig.dart';
import 'package:gloss_editor/mc/rigs/mc_rigs.dart';
import 'package:gloss_editor/stage/world_models.dart';
import 'package:gloss_editor/stage/world_pack.dart';
import 'package:test/test.dart';

import 'support/mesh_reading.dart';
import 'support/pack_models.dart';

Bounds3 _boundsOf(McRig rig, {McRigPose pose = McRigPose.rest}) =>
    McBody(rig)
        .parts(texture: rig.id, pose: pose)
        .map((FigurePart part) => part.matrix.applyBounds(part.mesh.bounds))
        .reduce((Bounds3 a, Bounds3 b) => a.union(b));

/// One box of 8 by 12 by 4 pixels, unfolded at the corner of its texture.
List<List<MeshCorner>> _box({bool mirror = false}) => quadsOf(
  McBody(
    McRig(
      id: 'box',
      textureHeight: 64,
      heightBlocks: 1,
      eyeHeightBlocks: .5,
      parts: <McRigPart>[
        McRigPart('box', Vector3.zero, <McBox>[
          McBox(Vector3.zero, const Vector3(8, 12, 4), 0, 0, mirror: mirror),
        ]),
      ],
    ),
  ).parts(texture: 'box').single.mesh,
);

/// The left and right limit in pixels of the texture on the side where
/// [place] is [at].
(double, double) _across(
  List<List<MeshCorner>> quads,
  double Function(Vector3 at) place,
  double at,
) {
  final List<double> us = quads
      .firstWhere(
        (List<MeshCorner> quad) =>
            quad.every((MeshCorner it) => (place(it.place) - at).abs() < 1e-6),
      )
      .map((MeshCorner it) => it.u * 64)
      .toList();
  return (us.reduce(math.min), us.reduce(math.max));
}

void main() {
  test('no box reads beyond its texture', () {
    for (final String id in mcRiggedEntityTypes) {
      for (final bool slim in <bool>[false, true]) {
        final McRig rig = mcRigById(id, slim: slim)!;
        for (final McRigPart part in rig.parts) {
          for (final McBox box in part.boxes) {
            expect(
              box.u + 2 * box.size.z + 2 * box.size.x,
              lessThanOrEqualTo(rig.textureWidth),
              reason: '$id ${part.name}',
            );
            expect(
              box.v + box.size.z + box.size.y,
              lessThanOrEqualTo(rig.textureHeight),
              reason: '$id ${part.name}',
            );
          }
        }
      }
    }
  });

  test('all stand on their feet and are as tall as they are hit', () {
    for (final String id in mcRiggedEntityTypes) {
      final McRig rig = mcRigById(id, slim: false)!;
      final Bounds3 bounds = _boundsOf(rig);
      expect(bounds.min.y, closeTo(0, .03), reason: id);
      expect(bounds.max.y, closeTo(rig.heightBlocks, .3), reason: id);
    }
  });

  test('a slim player has thinner arms and nothing else', () {
    final McRig wide = mcPlayerRig(slim: false), slim = mcPlayerRig(slim: true);
    for (final (int at, McRigPart part) in wide.parts.indexed) {
      final double width = slim.parts[at].boxes.first.size.x;
      expect(
        width,
        part.boxes.first.size.x - (part.name.endsWith('arm') ? 1 : 0),
        reason: part.name,
      );
    }
  });

  group('the texture around a box', () {
    test('top, right side, front, left side and back', () {
      final List<List<MeshCorner>> quads = _box();
      expect(quads, hasLength(6));
      double x(Vector3 at) => at.x;
      double z(Vector3 at) => at.z;
      double y(Vector3 at) => at.y;
      expect(_across(quads, x, 0), (0, 4));
      expect(_across(quads, z, 0), (4, 12));
      expect(_across(quads, x, .5), (12, 16));
      expect(_across(quads, z, -.25), (16, 24));
      expect(_across(quads, y, 0), (4, 12));
      expect(_across(quads, y, -.75), (12, 20));
    });

    test('a mirrored limb swaps its sides and its front', () {
      final List<List<MeshCorner>> plain = _box(),
          mirrored = _box(mirror: true);
      double x(Vector3 at) => at.x;
      expect(_across(mirrored, x, 0), _across(plain, x, .5));
      expect(_across(mirrored, x, .5), _across(plain, x, 0));
      double front(List<List<MeshCorner>> quads) => quads
          .firstWhere(
            (List<MeshCorner> quad) =>
                quad.every((MeshCorner it) => it.place.z.abs() < 1e-6),
          )
          .firstWhere((MeshCorner it) => it.place.x.abs() < 1e-6)
          .u;
      expect(front(plain) * 64, 4);
      expect(front(mirrored) * 64, 12);
    });

    test('a mirrored limb is seen from outside too', () {
      for (final bool mirror in <bool>[false, true]) {
        for (final List<MeshCorner> quad in _box(mirror: mirror)) {
          final Vector3 across = quad[2].place - quad[0].place;
          final Vector3 other = quad[3].place - quad[1].place;
          final Vector3 out = other.cross(across).normalized;
          final Vector3 middle = (quad[0].place + quad[2].place) * .5;
          final Vector3 from = middle - const Vector3(.25, -.375, -.125);
          expect(out.dot(from), greaterThan(0));
        }
      }
    });
  });

  test('clothes over the skin are parts of their own', () {
    final List<FigurePart> parts = McBody(mcPlayerRig(slim: false))
        .parts(texture: 'player');
    expect(parts, hasLength(12));
    expect(
      parts.where((FigurePart part) => part.surface == Surface.mixed),
      hasLength(6),
    );
  });

  test('a sheep wears its wool only when it has one', () {
    final McBody sheep = McBody(mcSheepRig);
    final int bare = sheep.parts(texture: 'sheep').length;
    final List<FigurePart> woolly = sheep.parts(
      texture: 'sheep',
      coat: 'sheep_wool',
    );
    expect(woolly.length, greaterThan(bare));
    expect(woolly.map((FigurePart part) => part.texture).toSet(), <String>{
      'sheep',
      'sheep_wool',
    });
  });

  group('standing', () {
    test('a zombie reaches out, a player lets his arms hang', () {
      final Bounds3 zombie = _boundsOf(
        mcZombieRig,
        pose: mcStandingPose(mcZombieRig),
      );
      final McRig player = mcPlayerRig(slim: false);
      expect(zombie.max.z, greaterThan(.6));
      expect(
        _boundsOf(player, pose: mcStandingPose(player)).max.z,
        lessThan(.35),
      );
    });

    test('arms sway with the age', () {
      final McRig player = mcPlayerRig(slim: false);
      expect(
        mcStandingPose(player, age: 30).turns['right_arm'],
        isNot(mcStandingPose(player).turns['right_arm']),
      );
    });

    test('legs swing against each other and arms against the legs', () {
      final McRig player = mcPlayerRig(slim: false);
      final McRigPose rests = mcStandingPose(player);
      final McRigPose walks = mcStandingPose(player, walk: const McWalk(0, .5));
      double swing(String part) => walks.turns[part]!.x - rests.turns[part]!.x;
      // `Mth.cos(pos * 0.6662F) * 1.4F * speed`, in degrees.
      expect(swing('right_leg'), closeTo(.7 * 180 / math.pi, 1e-9));
      expect(swing('left_leg'), closeTo(-.7 * 180 / math.pi, 1e-9));
      expect(swing('right_arm'), closeTo(-.5 * 180 / math.pi, 1e-9));
      expect(swing('left_arm'), closeTo(.5 * 180 / math.pi, 1e-9));
      expect(
        mcStandingPose(mcZombieRig, walk: const McWalk(0, 1)).turns['left_arm'],
        mcStandingPose(mcZombieRig).turns['left_arm'],
      );
    });

    test('four legs swing crosswise', () {
      final McRigPose walks = mcStandingPose(
        mcRigById('pig', slim: false)!,
        walk: const McWalk(0, 1),
      );
      final double near = walks.turns['right_hind_leg']!.x;
      expect(near, greaterThan(0));
      expect(walks.turns['left_front_leg']!.x, near);
      expect(walks.turns['left_hind_leg']!.x, closeTo(-near, 1e-9));
      expect(walks.turns['right_front_leg']!.x, closeTo(-near, 1e-9));
    });

    test('a sneaking player is lower and keeps his feet on the ground', () {
      final McRig player = mcPlayerRig(slim: false);
      final Bounds3 low = _boundsOf(
        player,
        pose: mcStandingPose(player, sneaks: true),
      );
      expect(low.min.y, closeTo(0, .03));
      expect(low.max.y, lessThan(_boundsOf(player).max.y - .2));
    });
  });

  test('a skin of the client has its own arms and no cape', () async {
    final WorldModels models = await packModels();
    double arm(List<FigurePart> body) {
      final Bounds3 bounds = body
          .firstWhere((FigurePart part) => part.name == 'right_arm')
          .mesh
          .bounds;
      return (bounds.max.x - bounds.min.x) * 16;
    }

    final List<FigurePart> alex = models.body('player', skin: 'slim/alex');
    expect(alex.map((FigurePart part) => part.texture).toSet(), <String>{
      '$worldPackFolder/entity/player/slim/alex.png',
    });
    expect(arm(alex), closeTo(3, 1e-6));
    expect(arm(models.body('player', skin: 'wide/alex')), closeTo(4, 1e-6));
    // The person of the sample keeps his own.
    expect(arm(models.body('player')), closeTo(4, 1e-6));
    expect(
      models.body('player').map((FigurePart part) => part.texture).toSet(),
      <String>{'player', 'player_cape'},
    );
    expect(
      identical(
        models.body('player', skin: 'slim/zuri').first.mesh,
        alex.first.mesh,
      ),
      isTrue,
    );
  });

  test('a head alone stands on its chin', () {
    final Bounds3 bounds = _boundsOf(mcHeadRig);
    expect(bounds.min.y, closeTo(-.5 / 16 * .9375, 1e-6));
    expect(bounds.max.y, closeTo(8.5 / 16 * .9375, 1e-6));
  });

  test('entity types are read as the plugin writes them', () {
    expect(mcRigForEntityType('ZOMBIE'), 'zombie');
    expect(mcRigForEntityType('minecraft:cow'), 'cow');
    expect(mcRigForEntityType('minecraft:allay'), isNull);
  });
}
