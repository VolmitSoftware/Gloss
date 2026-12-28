import 'dart:typed_data';

import 'package:block_stage/block_stage.dart';
import 'package:test/test.dart';

TileImage sheet(int Function(int x, int y) argbAt) {
  final Uint8List rgba = Uint8List(32 * 16 * 4);
  for (int y = 0; y < 16; y++) {
    for (int x = 0; x < 32; x++) {
      final int colour = argbAt(x, y), at = (y * 32 + x) * 4;
      rgba[at] = (colour >> 16) & 0xFF;
      rgba[at + 1] = (colour >> 8) & 0xFF;
      rgba[at + 2] = colour & 0xFF;
      rgba[at + 3] = (colour >> 24) & 0xFF;
    }
  }
  return TileImage(32, 16, rgba);
}

double coverage(Uint8List level, int width, int from, int size) {
  int covered = 0;
  for (int y = 0; y < size; y++) {
    for (int x = 0; x < size; x++) {
      if (level[(y * width + from + x) * 4 + 3] > 127) covered++;
    }
  }
  return covered / (size * size);
}

void main() {
  test('a tile never takes the colour of its neighbour', () {
    final List<Uint8List> levels = sheet(
      (int x, int y) => x < 16 ? 0xFFFF0000 : 0xFF0000FF,
    ).smaller();
    expect(levels, hasLength(4));
    expect(levels[3], <int>[255, 0, 0, 255, 0, 0, 255, 255]);
  });

  test('thin leaves keep covering as much', () {
    // One pixel in three, as in a leaf texture.
    final TileImage leaves = sheet(
      (int x, int y) =>
          (x * 7 + y * 5) % 3 != 0 || x >= 16 ? 0xFF40A030 : 0x00000000,
    );
    final List<Uint8List> levels = leaves.smaller();
    final double first = coverage(leaves.multiplied(), 32, 0, 16);
    expect(first, closeTo(0.66, 0.03));
    expect(coverage(levels[0], 16, 0, 8), closeTo(first, 0.25));
    expect(coverage(levels[1], 8, 0, 4), closeTo(first, 0.35));
  });

  test('cut-outs do not go dark at their edges', () {
    final List<Uint8List> levels = sheet(
      (int x, int y) => x.isEven ? 0xFFFFFFFF : 0x00000000,
    ).smaller();
    for (int i = 0; i < levels[0].length; i += 4) {
      // Multiplied by alpha, so white stays as bright as it is thick.
      expect(levels[0][i], closeTo(levels[0][i + 3], 2));
    }
  });

  test('a strip plays its frames in its order', () {
    final Uint8List rgba = Uint8List(4 * 4 * 16 * 4);
    final TileStrip water = TileStrip(4, 64, rgba, ticks: 2);
    expect(water.frames, hasLength(16));
    expect(water.frameAt(5.5), 2);
    expect(water.changesIn(5.5), 0.5);
    final TileStrip lava = TileStrip.swinging(4, 16, rgba.sublist(0, 256));
    expect(
      <int>[for (int i = 0; i < 7; i++) lava.frameAt(i * 1.0)],
      <int>[0, 1, 2, 3, 2, 1, 0],
    );
  });
}
