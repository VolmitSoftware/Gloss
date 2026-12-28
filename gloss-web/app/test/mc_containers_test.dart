/// Chests, shulker boxes, pots and minecarts, with the numbers of the client.
library;

import 'dart:io';

import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/mc/assets/mc_display_pose.dart';
import 'package:gloss_editor/mc/rigs/mc_container_rigs.dart';
import 'package:gloss_editor/stage/world_models.dart';
import 'package:gloss_editor/stage/world_pack.dart';
import 'package:test/test.dart';

import 'support/memory_host.dart';
import 'support/mesh_reading.dart';
import 'support/pack_models.dart';

Bounds3 _boundsOf(Iterable<FigurePart> parts) => parts
    .map((FigurePart part) => part.matrix.applyBounds(part.mesh.bounds))
    .reduce((Bounds3 a, Bounds3 b) => a.union(b));

FigurePart _part(List<FigurePart> parts, String name) =>
    parts.firstWhere((FigurePart part) => part.name == name);

void _expectBounds(Bounds3 found, Vector3 min, Vector3 max) {
  for (final (Vector3 is_, Vector3 wanted) in <(Vector3, Vector3)>[
    (found.min, min),
    (found.max, max),
  ]) {
    expect((is_ - wanted).length, lessThan(1e-3), reason: '$is_ not $wanted');
  }
}

void main() {
  late WorldModels models;
  setUpAll(() async => models = await packModels());

  test('every sheet is in the pack', () {
    const DiskFiles files = DiskFiles();
    expect(mcContainerSheets, hasLength(27));
    for (final String sheet in mcContainerSheets) {
      final String path = '$worldPackFolder/${mcContainerSheet(sheet)}';
      expect(File('${files.web}/$path').existsSync(), isTrue, reason: path);
    }
  });

  test('a chest stands on the ground with its lock to the south', () {
    final List<FigurePart> chest = models.body('chest');
    _expectBounds(
      _boundsOf(chest),
      const Vector3(-7 / 16, 0, -7 / 16),
      const Vector3(7 / 16, 14 / 16, .5),
    );
    _expectBounds(
      _boundsOf(<FigurePart>[_part(chest, 'lock')]),
      const Vector3(-1 / 16, 7 / 16, 7 / 16),
      const Vector3(1 / 16, 11 / 16, .5),
    );
    expect(chest.first.texture, '$worldPackFolder/entity/chest/normal.png');
  });

  test('its front reads the row of the sheet from the bottom to the top', () {
    final FigurePart bottom = _part(models.body('chest'), 'bottom');
    final List<MeshCorner> front = quadsOf(bottom.mesh).firstWhere(
      (List<MeshCorner> quad) => quad.every(
        (MeshCorner it) =>
            (bottom.matrix.apply(it.place).z - 7 / 16).abs() < 1e-6,
      ),
    );
    for (final MeshCorner corner in front) {
      final Vector3 at = bottom.matrix.apply(corner.place);
      expect(corner.v * 64, closeTo(at.y > .3 ? 43 : 33, 1e-3));
      expect(corner.u * 64, closeTo(at.x > 0 ? 42 : 56, 1e-3));
    }
  });

  test('its lid turns about the back', () {
    final List<FigurePart> open = models.body('chest', open: 1);
    final Bounds3 lid = _boundsOf(<FigurePart>[_part(open, 'lid')]);
    expect(lid.max.y, closeTo(9 / 16 + 14 / 16, 1e-6));
    expect(lid.min.y, closeTo(9 / 16, 1e-6));
    expect(lid.min.z, closeTo(-7 / 16 - 5 / 16, 1e-6));
    expect(lid.max.z, closeTo(-7 / 16, 1e-6));
    // The client slows the lid down at the end.
    final Bounds3 half = _boundsOf(<FigurePart>[
      _part(models.body('chest', open: .5), 'lid'),
    ]);
    expect(half.max.y, greaterThan(9 / 16 + 13 / 16));
  });

  test('waxed copper looks like copper', () {
    expect(
      models.body('waxed_exposed_copper_chest').first.texture,
      models.body('exposed_copper_chest').first.texture,
    );
  });

  test('a shulker box fills its block and opens upwards', () {
    final List<FigurePart> closed = models.body('red_shulker_box');
    _expectBounds(
      _boundsOf(closed),
      const Vector3(-.5, 0, -.5),
      const Vector3(.5, 1, .5),
    );
    expect(
      closed.first.texture,
      '$worldPackFolder/entity/shulker/shulker_red.png',
    );
    expect(
      _boundsOf(models.body('shulker_box', open: 1)).max.y,
      closeTo(1.5, 1e-3),
    );
  });

  test('a pot is as high as its neck', () {
    final Bounds3 pot = _boundsOf(models.body('decorated_pot'));
    expect(pot.min.y, closeTo(0, 1e-6));
    expect(pot.max.y, closeTo(19.9 / 16, 1e-6));
    expect(pot.size.x, closeTo(14 / 16, 1e-6));
  });

  test('a minecart is longer than it is wide, along its way', () {
    final Bounds3 cart = _boundsOf(models.body('minecart'));
    _expectBounds(
      cart,
      const Vector3(-.5, 1 / 16, -10 / 16),
      const Vector3(.5, .375 + 5 / 16, 10 / 16),
    );
  });

  test('what a minecart carries stands in it, its front to the south', () {
    final List<FigurePart> cart = models.body('chest_minecart');
    final Bounds3 lock = _boundsOf(<FigurePart>[_part(cart, 'lock')]);
    expect(lock.center.x, closeTo(0, 1e-6));
    expect(lock.max.z, closeTo(.375, 1e-6));
    expect(_boundsOf(cart).max.y, closeTo(.375 + .75 * 14 / 16, 1e-6));
    final Bounds3 furnace = _boundsOf(<FigurePart>[
      models.body('furnace_minecart').last,
    ]);
    expect(furnace.min.y, closeTo(.375 - .75 * 2 / 16, 1e-6));
    expect(furnace.size.y, closeTo(.75, 1e-6));
    expect(models.body('hopper_minecart').last.name, 'hopper');
  });

  test('a chest is an item as well', () {
    for (final String id in <String>['chest', 'lime_shulker_box']) {
      final Bounds3 item = _boundsOf(models.item(id));
      expect(item.center.length, lessThan(.08), reason: id);
    }
    expect(
      _boundsOf(models.item('chest', pose: McDisplayPose.ground)).size.x,
      lessThan(.25),
    );
  });
}
