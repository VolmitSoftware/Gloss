import 'dart:typed_data';

import 'package:block_stage/block_stage.dart';
import 'package:test/test.dart';

import 'volumes.dart';

typedef Corner = ({Vector3 place, double shade, double sky, double block});

List<Corner> cornersOf(Mesh mesh, {required Vector3 normal}) {
  final ByteData data = ByteData.sublistView(mesh.vertices);
  return <Corner>[
    for (int at = 0; at < data.lengthInBytes; at += Mesh.stride)
      if (data.getInt8(at + 28) == (normal.x * 127).round() &&
          data.getInt8(at + 29) == (normal.y * 127).round() &&
          data.getInt8(at + 30) == (normal.z * 127).round())
        (
          place: Vector3(
            data.getFloat32(at, Endian.host),
            data.getFloat32(at + 4, Endian.host),
            data.getFloat32(at + 8, Endian.host),
          ),
          shade: data.getUint8(at + 31) / 255,
          sky: data.getUint8(at + 36) / 16,
          block: data.getUint8(at + 37) / 16,
        ),
  ];
}

Ground groundOf(
  Map<(int, int, int), StageBlock> blocks, {
  GroundPlain? plain,
}) => Ground(
  blocks: MapVolume(blocks),
  box: const BlockBox(-8, 0, -8, 8, 8, 8),
  plain: plain,
);

Mesh meshOf(Ground ground) => ground.meshesOf(ground.parts.single)[0]!;

void main() {
  const Vector3 up = Vector3(0, 1, 0);

  test('an open floor is evenly bright', () {
    final Mesh mesh = meshOf(groundOf(floor(-8, 8)));
    for (final Corner corner in cornersOf(mesh, normal: up)) {
      expect(corner.shade, 1);
      expect(corner.sky, 15);
      expect(corner.place.y, 1);
    }
  });

  test('sides between solid blocks are left out', () {
    final Mesh mesh = meshOf(groundOf(floor(-8, 8)));
    // 256 tops, 256 undersides and 64 sides around the edge.
    expect(mesh.quadCount, 256 + 256 + 64);
  });

  test('land around the box hides its undersides and edges', () {
    const GroundPlain plain = GroundPlain(tile: wholeTile, y: 1);
    final Mesh mesh = meshOf(groundOf(floor(-8, 8), plain: plain));
    expect(mesh.quadCount, 256);
  });

  test('a wall darkens the floor along its foot', () {
    final Map<(int, int, int), StageBlock> blocks = floor(-8, 8);
    for (int z = -8; z < 8; z++) {
      blocks[(0, 1, z)] = stone;
    }
    final List<Corner> corners = cornersOf(
      meshOf(groundOf(blocks)),
      normal: up,
    ).where((Corner c) => c.place.y == 1 && c.place.z == 0).toList();
    final Corner foot = corners.firstWhere((Corner c) => c.place.x == 1);
    final Corner away = corners.firstWhere((Corner c) => c.place.x == 3);
    // Two of the four places are solid: (0.2 + 0.2 + 1 + 1) / 4.
    expect(foot.shade, closeTo(0.6, 0.005));
    expect(away.shade, 1);
  });

  test('a corner behind two walls counts three dark places', () {
    final Map<(int, int, int), StageBlock> blocks = floor(-8, 8);
    blocks[(0, 1, 1)] = stone;
    blocks[(1, 1, 0)] = stone;
    blocks[(0, 2, 1)] = stone;
    blocks[(1, 2, 0)] = stone;
    final Corner corner = cornersOf(meshOf(groundOf(blocks)), normal: up)
        .firstWhere(
          (Corner c) => c.place == const Vector3(1, 1, 1) && c.shade < 0.5,
        );
    expect(corner.shade, closeTo((0.2 * 3 + 1) / 4, 0.005));
  });

  test('torch light falls by one a block', () {
    final Map<(int, int, int), StageBlock> blocks = floor(-8, 8);
    blocks[(0, 1, 0)] = torch;
    final Ground ground = groundOf(blocks);
    expect(ground.lightAt(const Vector3(0.5, 1.5, 0.5)).block, 14);
    expect(ground.lightAt(const Vector3(3.5, 1.5, 0.5)).block, 11);
    expect(ground.lightAt(const Vector3(3.5, 2.5, 2.5)).block, 8);
  });

  test('a roof takes the sky light away step by step', () {
    final Map<(int, int, int), StageBlock> blocks = floor(-8, 8);
    for (int x = -4; x <= 4; x++) {
      for (int z = -4; z <= 4; z++) {
        blocks[(x, 3, z)] = stone;
      }
    }
    final Ground ground = groundOf(blocks);
    expect(ground.lightAt(const Vector3(5.5, 1.5, 0.5)).sky, 15);
    expect(ground.lightAt(const Vector3(4.5, 1.5, 0.5)).sky, 14);
    expect(ground.lightAt(const Vector3(0.5, 1.5, 0.5)).sky, 10);
  });

  test('a changed block renews its own part and what its light reaches', () {
    final Map<(int, int, int), StageBlock> blocks = floor(-8, 40);
    final Ground ground = Ground(
      blocks: MapVolume(blocks),
      box: const BlockBox(-8, 0, -8, 40, 8, 40),
    );
    for (final GroundPart part in ground.parts) {
      ground.meshesOf(part);
    }
    final Mesh far = ground.meshesOf(ground.parts.last)[0]!;
    blocks[(0, 1, 0)] = torch;
    ground.changed(0, 1, 0);
    expect(ground.parts.first.meshes, isNull);
    expect(identical(ground.meshesOf(ground.parts.last)[0], far), isTrue);
  });

  test('a shadow falls on the highest solid block below', () {
    final Map<(int, int, int), StageBlock> blocks = floor(-8, 8);
    blocks[(2, 1, 2)] = stone;
    const GroundPlain plain = GroundPlain(tile: wholeTile, y: 1);
    final Ground ground = groundOf(blocks, plain: plain);
    expect(ground.surfaceBelow(2.5, 2.5, 6), 2);
    expect(ground.surfaceBelow(0.5, 0.5, 6), 1);
    expect(ground.surfaceBelow(30.5, 0.5, 6), 1);
    expect(ground.surfaceBelow(2.5, 2.5, 1.5), 1);
  });

  test('a grown box of 96 by 96 is lit and meshed in time', () {
    final Stopwatch watch = Stopwatch()..start();
    final Ground ground = Ground(
      blocks: MapVolume(floor(-48, 48)),
      box: const BlockBox(-48, 0, -48, 48, 24, 48),
    );
    for (final GroundPart part in ground.parts) {
      ground.meshesOf(part);
    }
    expect(watch.elapsedMilliseconds, lessThan(1000));
  });
}
