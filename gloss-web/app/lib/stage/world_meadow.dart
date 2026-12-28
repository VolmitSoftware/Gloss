import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';

import '../mc/assets/mc_model_resolver.dart';
import '../mc/assets/mc_tint.dart';
import '../mc/assets/mc_uv.dart';
import '../mc/mesh/block_quads.dart';
import 'world_pack.dart';

/// Where a stage puts what it shows. The grass lies at height 0, and a viewer
/// stands to the south.
abstract final class MeadowPlace {
  static const Vector3 spawn = Vector3(0.5, 0, 0.5);

  /// Something thrown to the east from here comes down in the pool.
  static const Vector3 shore = Vector3(6.5, 0, 0.5);

  static const Vector3 pool = Vector3(11.5, 0, 0.5);
}

Ground meadowOf(WorldPackIndex index) {
  final _Blocks blocks = _Blocks(index);
  return Ground(
    blocks: _Meadow(blocks),
    box: _Meadow.box,
    sheets: const <GroundSheet>[
      GroundSheet(WorldPackIndex.blocks),
      GroundSheet('water', seeThrough: true),
    ],
    plain: GroundPlain(tile: blocks.tile('grass_block_top'), tint: mcTintGrass),
  );
}

/// Blocks of the pack as the ground takes them.
final class _Blocks {
  _Blocks(this._index);

  final WorldPackIndex _index;

  List<double> tile(String texture) {
    final McUvRect? uv = _index.manifest.blocks.uv('block/$texture');
    return uv == null
        ? const <double>[0, 0, 0, 0]
        : <double>[uv.u0, uv.v0, uv.u1, uv.v1];
  }

  List<BlockQuad> quads(String model, {int tint = mcTintNone, int turns = 0}) {
    final McResolvedModel? found = _index.models.resolveModel('block/$model');
    if (found == null) return const <BlockQuad>[];
    return mcBlockQuads(
      found,
      uv: _index.manifest.blocks.uv,
      tint: (int? at) => at == null ? mcTintNone : tint,
      turns: turns,
    );
  }

  StageBlock full(String model, {int tint = mcTintNone, int turns = 0}) =>
      StageBlock.solid(quads(model, tint: tint, turns: turns));

  /// Something one can walk through.
  StageBlock plant(String model, {int tint = mcTintNone}) =>
      StageBlock(quads: quads(model, tint: tint));
}

/// 96 by 96 blocks of grass with a path in the west, a pool in the east, and
/// trees and a wall far enough behind to stay clear of what is shown.
final class _Meadow implements BlockVolume {
  _Meadow(_Blocks blocks) {
    _lay(blocks);
    _path(blocks);
    _pool();
    _plant(blocks);
    _wall(blocks);
  }

  static const BlockBox box = BlockBox(-48, -3, -48, 48, 9, 48);

  final List<StageBlock?> _at = List<StageBlock?>.filled(
    box.width * box.height * box.depth,
    null,
  );

  static int _index(int x, int y, int z) =>
      ((y - box.minY) * box.depth + z - box.minZ) * box.width + x - box.minX;

  @override
  StageBlock? blockAt(int x, int y, int z) =>
      box.contains(x, y, z) ? _at[_index(x, y, z)] : null;

  void _put(int x, int y, int z, StageBlock? block) {
    if (box.contains(x, y, z)) _at[_index(x, y, z)] = block;
  }

  void _lay(_Blocks blocks) {
    // The client turns each block of grass by its place.
    final List<StageBlock> grass = <StageBlock>[
      for (int turns = 0; turns < 4; turns++)
        blocks.full('grass_block', tint: mcTintGrass, turns: turns),
    ];
    final StageBlock dirt = blocks.full('dirt'), stone = blocks.full('stone');
    final StageBlock blade = blocks.plant('short_grass', tint: mcTintGrass);
    final List<StageBlock> flowers = <StageBlock>[
      for (final String name in const <String>[
        'poppy',
        'dandelion',
        'oxeye_daisy',
        'cornflower',
      ])
        blocks.plant(name),
    ];
    for (int z = box.minZ; z < box.maxZ; z++) {
      for (int x = box.minX; x < box.maxX; x++) {
        _put(x, -1, z, grass[variantAt(x, -1, z, 4)]);
        _put(x, -2, z, dirt);
        _put(x, -3, z, stone);
        if (_isKeptClear(x, z)) continue;
        final double wave = math.sin(x * 1.7 + z * 0.9) * math.sin(z * 2.3 - x);
        if (wave > 0.6) _put(x, 0, z, blade);
        if (wave < -0.94) _put(x, 0, z, flowers[variantAt(x, 0, z, 4)]);
      }
    }
  }

  /// Blades of grass flicker behind letters, so none stand around the place of
  /// the subject, nor before and behind it as a viewer sees it.
  static bool _isKeptClear(int x, int z) {
    final double dx = x + 0.5 - MeadowPlace.spawn.x;
    final double dz = z + 0.5 - MeadowPlace.spawn.z;
    final double far = math.sqrt(dx * dx + dz * dz);
    if (far < 8) return true;
    return far < 16 && dx.abs() < dz.abs() * math.tan(35 * degree);
  }

  void _path(_Blocks blocks) {
    final StageBlock path = StageBlock(
      quads: blocks.quads('dirt_path'),
      dims: 1,
      boxes: const <Bounds3>[Bounds3(Vector3.zero, Vector3(1, 15 / 16, 1))],
    );
    for (int z = box.minZ; z < box.maxZ; z++) {
      final int left = (math.sin(z / 9 + 0.6) * 3).round() - 10;
      for (int x = left; x < left + 3; x++) {
        _put(x, -1, z, path);
        _put(x, 0, z, null);
      }
    }
  }

  void _pool() {
    final StageBlock water = StageBlock(
      quads: cubeQuads(
        List<List<double>>.filled(6, const <double>[0, 0, 1, 1]),
        colours: List<int>.filled(6, mcTintWater),
        sheet: 1,
        top: 8 / 9,
      ),
      joins: 'water',
      dims: 1,
    );
    for (int z = -3; z < 4; z++) {
      for (int x = 7; x < 16; x++) {
        final double dx = (x + 0.5 - MeadowPlace.pool.x) / 4.4;
        final double dz = (z + 0.5 - MeadowPlace.pool.z) / 3.2;
        if (dx * dx + dz * dz > 1) continue;
        _put(x, -1, z, water);
        _put(x, 0, z, null);
      }
    }
  }

  void _plant(_Blocks blocks) {
    final StageBlock log = blocks.full('oak_log');
    final StageBlock leaves = StageBlock(
      quads: blocks.quads('oak_leaves', tint: mcTintFoliage),
      shades: true,
      dims: 1,
    );
    for (final (int x, int z, int tall) in const <(int, int, int)>[
      (-6, -12, 5),
      (-15, -10, 6),
      (10, -13, 6),
      (16, -9, 5),
      (1, -26, 6),
      (-20, 3, 5),
      (24, 7, 6),
      (-15, 15, 5),
      (8, 19, 6),
      (19, 21, 5),
      (-4, 27, 5),
      (28, -18, 6),
      (-29, -19, 6),
      (-31, 22, 5),
    ]) {
      for (int y = tall - 3; y <= tall; y++) {
        final int reach = y > tall - 2 ? 1 : 2;
        for (int dz = -reach; dz <= reach; dz++) {
          for (int dx = -reach; dx <= reach; dx++) {
            final bool corner = dx.abs() == reach && dz.abs() == reach;
            if (corner && (y == tall || variantAt(x + dx, y, z + dz, 2) == 0)) {
              continue;
            }
            _put(x + dx, y, z + dz, leaves);
          }
        }
      }
      for (int y = 0; y < tall; y++) {
        _put(x, y, z, log);
      }
    }
  }

  void _wall(_Blocks blocks) {
    final StageBlock bricks = blocks.full('stone_bricks');
    final StageBlock mossy = blocks.full('mossy_stone_bricks');
    for (int x = -1; x < 7; x++) {
      final int tall = x == -1 || x == 6 ? 3 : 2;
      for (int y = 0; y < tall; y++) {
        _put(x, y, -14, variantAt(x, y, -14, 3) == 0 ? mossy : bricks);
      }
    }
  }
}
