import 'dart:math' as math;
import 'dart:typed_data';

/// Pixels of a texture with everything its smaller versions need to know.
///
/// The tiles of a sheet lie on a grid of [cell] pixels. Every smaller version
/// is made inside its cell, so no tile takes the colour of its neighbour.
final class TileImage {
  TileImage(
    this.width,
    this.height,
    this.rgba, {
    this.cell = 16,
    this.levels = 4,
    this.repeats = false,
    this.smooth = false,
    this.keepsCover = true,
  }) : assert(rgba.length == width * height * 4);

  /// The skin of a figure: no grid, and only two smaller versions because its
  /// parts lie close together.
  TileImage.skin(int width, int height, Uint8List rgba)
    : this(width, height, rgba, cell: 8, levels: 2);

  /// The letters of the game font, which must not get bolder far away.
  TileImage.letters(int width, int height, Uint8List rgba)
    : this(width, height, rgba, levels: 3, keepsCover: false);

  final int width;
  final int height;

  /// Red, green, blue and alpha, not multiplied.
  final Uint8List rgba;

  final int cell;
  final int levels;

  /// Goes on past its edge instead of keeping inside a tile.
  final bool repeats;

  /// Blurred close up, as the client draws glint, shadow and sun.
  final bool smooth;

  /// Smaller versions of a cut-out cover as much as the picture itself.
  final bool keepsCover;

  int get levelCount {
    int count = 0;
    while (count < levels &&
        (width >> (count + 1)) > 0 &&
        (height >> (count + 1)) > 0 &&
        width % (2 << count) == 0 &&
        height % (2 << count) == 0) {
      count++;
    }
    return count;
  }

  /// This picture with its colours multiplied by alpha.
  Uint8List multiplied() {
    final Uint8List out = Uint8List.fromList(rgba);
    for (int i = 0; i < out.length; i += 4) {
      final int alpha = out[i + 3];
      if (alpha == 255) continue;
      out[i] = (out[i] * alpha + 127) ~/ 255;
      out[i + 1] = (out[i + 1] * alpha + 127) ~/ 255;
      out[i + 2] = (out[i + 2] * alpha + 127) ~/ 255;
    }
    return out;
  }

  /// Its smaller versions, the largest first, in the same way.
  List<Uint8List> smaller() {
    final List<Uint8List> out = <Uint8List>[];
    final int count = levelCount;
    if (count == 0) return out;
    final Float32List toLinear = _toLinear;
    Float32List last = Float32List(rgba.length);
    for (int i = 0; i < rgba.length; i += 4) {
      final double alpha = rgba[i + 3] / 255;
      last[i] = toLinear[rgba[i]] * alpha;
      last[i + 1] = toLinear[rgba[i + 1]] * alpha;
      last[i + 2] = toLinear[rgba[i + 2]] * alpha;
      last[i + 3] = alpha;
    }
    final List<double> coverage = _cellCoverage();
    int w = width, h = height;
    for (int level = 1; level <= count; level++) {
      final int nw = w >> 1, nh = h >> 1;
      final Float32List next = _halved(last, w, nw, nh);
      out.add(_finished(next, nw, nh, cell >> level, coverage));
      last = next;
      w = nw;
      h = nh;
    }
    return out;
  }

  static Float32List _halved(Float32List from, int stride, int nw, int nh) {
    final Float32List next = Float32List(nw * nh * 4);
    int at = 0;
    for (int y = 0; y < nh; y++) {
      int a = y * 2 * stride * 4;
      int b = a + stride * 4;
      for (int x = 0; x < nw; x++) {
        for (int c = 0; c < 4; c++) {
          next[at++] =
              (from[a + c] + from[a + 4 + c] + from[b + c] + from[b + 4 + c]) *
              0.25;
        }
        a += 8;
        b += 8;
      }
    }
    return next;
  }

  /// How much of a cell its cut-out covers; negative where nothing is cut.
  List<double> _cellCoverage() {
    final int across = width ~/ cell, down = height ~/ cell;
    final List<double> out = List<double>.filled(
      math.max(1, across * down),
      -1,
    );
    if (repeats || smooth || !keepsCover) return out;
    for (int cy = 0; cy < down; cy++) {
      for (int cx = 0; cx < across; cx++) {
        bool empty = false, solid = false;
        for (int y = 0; y < cell; y++) {
          int at = ((cy * cell + y) * width + cx * cell) * 4 + 3;
          for (int x = 0; x < cell; x++) {
            if (rgba[at] == 0) empty = true;
            if (rgba[at] > 127) solid = true;
            at += 4;
          }
        }
        if (!empty || !solid) continue;
        out[cy * across + cx] = _coverageOf(
          (int x, int y) =>
              rgba[((cy * cell + y) * width + cx * cell + x) * 4 + 3] / 255,
          cell,
          1,
        );
      }
    }
    return out;
  }

  Uint8List _finished(
    Float32List linear,
    int w,
    int h,
    int size,
    List<double> coverage,
  ) {
    final Uint8List out = Uint8List(w * h * 4);
    final int across = math.max(1, width ~/ cell);
    final List<double> gains = <double>[
      for (int i = 0; i < coverage.length; i++)
        coverage[i] < 0 || size < 2
            ? 1
            : _gainFor(linear, w, i % across, i ~/ across, size, coverage[i]),
    ];
    for (int y = 0; y < h; y++) {
      final int row = size == 0 ? 0 : (y ~/ size) * across;
      for (int x = 0; x < w; x++) {
        final int at = (y * w + x) * 4;
        final double alpha = linear[at + 3];
        if (alpha <= 0) continue;
        final int place = size == 0 ? 0 : row + x ~/ size;
        final double gain = place < gains.length ? gains[place] : 1;
        final double shown = math.min(1, alpha * gain);
        for (int c = 0; c < 3; c++) {
          out[at + c] = (_toEncoded(linear[at + c] / alpha) * shown).round();
        }
        out[at + 3] = (shown * 255).round();
      }
    }
    return out;
  }

  // The client's rule: scale alpha until the cut-out covers what it covered.
  static double _gainFor(
    Float32List linear,
    int stride,
    int cx,
    int cy,
    int size,
    double wanted,
  ) {
    double low = 0, high = 4, gain = 1, best = 1;
    double bestError = double.infinity;
    for (int i = 0; i < 5; i++) {
      final double got = _coverageOf(
        (int x, int y) =>
            linear[((cy * size + y) * stride + cx * size + x) * 4 + 3],
        size,
        gain,
      );
      final double error = (got - wanted).abs();
      if (error < bestError) {
        bestError = error;
        best = gain;
      }
      if (got == wanted) break;
      if (got < wanted) {
        low = gain;
      } else {
        high = gain;
      }
      gain = (low + high) / 2;
    }
    return best;
  }

  static double _coverageOf(
    double Function(int x, int y) alphaAt,
    int size,
    double gain,
  ) {
    int covered = 0;
    for (int y = 0; y < size - 1; y++) {
      for (int x = 0; x < size - 1; x++) {
        final double a = math.min(1, alphaAt(x, y) * gain);
        final double b = math.min(1, alphaAt(x + 1, y) * gain);
        final double c = math.min(1, alphaAt(x, y + 1) * gain);
        final double d = math.min(1, alphaAt(x + 1, y + 1) * gain);
        if (a > 0.5 && b > 0.5 && c > 0.5 && d > 0.5) {
          covered += 16;
          continue;
        }
        if (a <= 0.5 && b <= 0.5 && c <= 0.5 && d <= 0.5) continue;
        for (int i = 0; i < 16; i++) {
          final double fx = ((i & 3) + 0.5) / 4, fy = ((i >> 2) + 0.5) / 4;
          final double top = a + (b - a) * fx, low = c + (d - c) * fx;
          if (top + (low - top) * fy > 0.5) covered++;
        }
      }
    }
    return covered / (16 * (size - 1) * (size - 1));
  }

  static final Float32List _toLinear = Float32List.fromList(<double>[
    for (int i = 0; i < 256; i++)
      i / 255 <= 0.04045
          ? i / 255 / 12.92
          : math.pow((i / 255 + 0.055) / 1.055, 2.4).toDouble(),
  ]);

  static final Uint8List _encoded = Uint8List.fromList(<int>[
    for (int i = 0; i < 4096; i++)
      (255 *
              (i / 4095 <= 0.0031308
                  ? i / 4095 * 12.92
                  : 1.055 * math.pow(i / 4095, 1 / 2.4) - 0.055))
          .round(),
  ]);

  static int _toEncoded(double linear) =>
      _encoded[(math.min(1, linear) * 4095).round()];
}

/// A texture that plays, with its frames under each other.
final class TileStrip {
  TileStrip(
    int width,
    int height,
    Uint8List rgba, {
    int? frameHeight,
    this.ticks = 1,
    this._order,
  }) : frames = <TileImage>[
         for (
           int y = 0;
           y + (frameHeight ?? width) <= height;
           y += frameHeight ?? width
         )
           TileImage(
             width,
             frameHeight ?? width,
             Uint8List.sublistView(
               rgba,
               y * width * 4,
               (y + (frameHeight ?? width)) * width * 4,
             ),
           ),
       ];

  TileStrip.still(TileImage image)
    : frames = <TileImage>[image],
      ticks = 1,
      _order = null;

  /// Plays forwards and then back, as lava does.
  factory TileStrip.swinging(
    int width,
    int height,
    Uint8List rgba, {
    int ticks = 1,
  }) {
    final int count = height ~/ width;
    return TileStrip(
      width,
      height,
      rgba,
      ticks: ticks,
      order: <int>[
        for (int i = 0; i < count; i++) i,
        for (int i = count - 2; i > 0; i--) i,
      ],
    );
  }

  final List<TileImage> frames;

  /// How long each frame stands.
  final int ticks;
  final List<int>? _order;

  int frameAt(double time) {
    final int step = time ~/ ticks;
    final List<int>? order = _order;
    return order == null ? step % frames.length : order[step % order.length];
  }

  /// Ticks until the next frame.
  double changesIn(double time) =>
      frames.length < 2 ? double.infinity : ticks - time % ticks;
}
