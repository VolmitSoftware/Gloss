import 'dart:typed_data';

import '../sky/stage_sky.dart';
import 'stage_block.dart';

/// The blocks of a box with the light that reaches each place.
final class BlockGrid {
  BlockGrid(this.volume, this.box, {this.plainY})
    : width = box.width + _rim * 2,
      depth = box.depth + _rim * 2,
      height = box.height + _rim * 2 {
    final int count = width * depth * height;
    cells = List<StageBlock?>.filled(count, null);
    light = Uint8List(count);
    _flags = Uint8List(count);
    _read();
    _relight();
  }

  /// Places around the box that a corner may ask for.
  static const int _rim = 2;
  static const int _full = 1;
  static const int _shades = 2;

  final BlockVolume volume;
  final BlockBox box;

  /// Top of the land around the box, which hides the sides below it.
  final int? plainY;

  final int width;
  final int depth;
  final int height;
  late final List<StageBlock?> cells;

  /// Sky light in the upper half of a byte, block light in the lower one.
  late final Uint8List light;
  late final Uint8List _flags;

  int get stepY => width * depth;
  int get stepZ => width;

  int indexOf(int x, int y, int z) =>
      (x - box.minX + _rim) +
      (z - box.minZ + _rim) * width +
      (y - box.minY + _rim) * width * depth;

  bool hides(int index) => _flags[index] & _full != 0;
  bool shades(int index) => _flags[index] & _shades != 0;

  StageBlock? blockAt(int x, int y, int z) =>
      box.contains(x, y, z) ? cells[indexOf(x, y, z)] : null;

  StageLight lightAt(int x, int y, int z) {
    if (!_known(x, y, z)) {
      final int? plain = plainY;
      return StageLight(plain != null && y < plain ? 0 : 15, 0);
    }
    final int value = light[indexOf(x, y, z)];
    return StageLight((value >> 4).toDouble(), (value & 15).toDouble());
  }

  bool _known(int x, int y, int z) =>
      x >= box.minX - _rim &&
      x < box.maxX + _rim &&
      y >= box.minY - _rim &&
      y < box.maxY + _rim &&
      z >= box.minZ - _rim &&
      z < box.maxZ + _rim;

  /// Reads one place again and returns the light as it was before.
  Uint8List change(int x, int y, int z) {
    final Uint8List before = Uint8List.fromList(light);
    if (box.contains(x, y, z)) {
      _set(indexOf(x, y, z), volume.blockAt(x, y, z));
      _relight();
    }
    return before;
  }

  void _set(int index, StageBlock? block) {
    cells[index] = block;
    _flags[index] = block == null
        ? 0
        : (block.full ? _full : 0) | (block.shades ? _shades : 0);
  }

  void _read() {
    int index = 0;
    final int? plain = plainY;
    for (int y = box.minY - _rim; y < box.maxY + _rim; y++) {
      for (int z = box.minZ - _rim; z < box.maxZ + _rim; z++) {
        for (int x = box.minX - _rim; x < box.maxX + _rim; x++, index++) {
          if (box.contains(x, y, z)) {
            _set(index, volume.blockAt(x, y, z));
          } else if (plain != null && y < plain) {
            _flags[index] = _full | _shades;
          }
        }
      }
    }
  }

  int _dims(int index) {
    final StageBlock? block = cells[index];
    if (block != null) return block.dims;
    return _flags[index] & _full != 0 ? 15 : 0;
  }

  void _relight() {
    light.fillRange(0, light.length, 0);
    _lightSky();
    _lightBlocks();
  }

  void _lightSky() {
    final int columns = width * depth;
    final Int32List open = Int32List(columns);
    final int top = (height - 1) * columns;
    for (int column = 0; column < columns; column++) {
      int index = top + column;
      while (index >= 0 && _dims(index) == 0) {
        light[index] = 0xF0;
        index -= columns;
      }
      open[column] = index + columns;
    }
    final List<int> queue = <int>[];
    for (int column = 0; column < columns; column++) {
      int highest = open[column];
      final int x = column % width, z = column ~/ width;
      void beside(int other) {
        final int level = open[other] - other + column;
        if (level > highest) highest = level;
      }

      if (x > 0) beside(column - 1);
      if (x < width - 1) beside(column + 1);
      if (z > 0) beside(column - width);
      if (z < depth - 1) beside(column + width);
      // The lowest lit place also shines down into water or leaves.
      for (int at = open[column]; at <= highest && at <= top + column;) {
        queue.add(at);
        at += columns;
      }
    }
    _spread(queue, 4);
  }

  void _lightBlocks() {
    final List<int> queue = <int>[];
    for (int index = 0; index < cells.length; index++) {
      final int glows = cells[index]?.glows ?? 0;
      if (glows == 0) continue;
      light[index] = (light[index] & 0xF0) | glows;
      queue.add(index);
    }
    _spread(queue, 0);
  }

  void _spread(List<int> queue, int shift) {
    final int columns = width * depth;
    final int keep = shift == 4 ? 0x0F : 0xF0;
    for (int head = 0; head < queue.length; head++) {
      final int index = queue[head];
      final int level = (light[index] >> shift) & 15;
      if (level < 2) continue;
      final int column = index % columns;
      final int x = column % width, z = column ~/ width;
      void into(int next) {
        final int dims = _dims(next);
        final int reached = level - (dims > 1 ? dims : 1);
        if (reached <= ((light[next] >> shift) & 15)) return;
        light[next] = (light[next] & keep) | (reached << shift);
        queue.add(next);
      }

      if (x > 0) into(index - 1);
      if (x < width - 1) into(index + 1);
      if (z > 0) into(index - width);
      if (z < depth - 1) into(index + width);
      if (index >= columns) into(index - columns);
      if (index + columns < cells.length) into(index + columns);
    }
  }
}
