import 'package:block_stage/block_stage.dart';

/// Blocks by place, for tests.
final class MapVolume implements BlockVolume {
  MapVolume(this.blocks);

  final Map<(int, int, int), StageBlock> blocks;

  @override
  StageBlock? blockAt(int x, int y, int z) => blocks[(x, y, z)];
}

const List<double> wholeTile = <double>[0, 0, 0.5, 0.5];

final StageBlock stone = StageBlock.solid(
  cubeQuads(List<List<double>>.filled(6, wholeTile)),
);

final StageBlock lamp = StageBlock.solid(
  cubeQuads(List<List<double>>.filled(6, wholeTile)),
  glows: 15,
);

const StageBlock torch = StageBlock(quads: <BlockQuad>[], glows: 14);

/// A floor of stone whose top is y 1.
Map<(int, int, int), StageBlock> floor(int from, int to) =>
    <(int, int, int), StageBlock>{
      for (int x = from; x < to; x++)
        for (int z = from; z < to; z++) (x, 0, z): stone,
    };
