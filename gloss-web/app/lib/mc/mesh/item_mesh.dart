/// `builtin/generated`: a flat texture as an item a sixteenth of a block
/// thick, around the middle of its block.
///
/// Front and back are one quad each, the texture's alpha cuts them out. The
/// rims stand along the alpha edge and are joined into runs.
library;

import 'package:block_stage/block_stage.dart';

import '../assets/mc_uv.dart';

const double _front = 1 / 32;
const double _back = -1 / 32;

abstract interface class McPixelSource {
  int get width;
  int get height;

  /// 0 to 255; anything above 0 belongs to the item. 0 outside.
  int alphaAt(int x, int y);
}

final class McListPixels implements McPixelSource {
  const McListPixels(this.width, this.height, this.alpha);

  @override
  final int width;
  @override
  final int height;
  final List<int> alpha;

  @override
  int alphaAt(int x, int y) =>
      x < 0 || y < 0 || x >= width || y >= height ? 0 : alpha[y * width + x];
}

final class McItemLayer {
  const McItemLayer(this.pixels, this.uv, {this.colour = 0xFFFFFFFF});

  final McPixelSource pixels;
  final McUvRect uv;
  final int colour;
}

/// Later layers lie over earlier ones.
Mesh mcItemMesh(List<McItemLayer> layers) {
  final MeshBuilder builder = MeshBuilder(quads: 64);
  for (final (int at, McItemLayer layer) in layers.indexed) {
    if (_blank(layer.pixels)) continue;
    _LayerMesher(builder, layer, at).add();
  }
  return builder.build();
}

bool _blank(McPixelSource pixels) {
  for (int y = 0; y < pixels.height; y++) {
    for (int x = 0; x < pixels.width; x++) {
      if (pixels.alphaAt(x, y) > 0) return false;
    }
  }
  return true;
}

final class _LayerMesher {
  _LayerMesher(this.builder, this.layer, this.at);

  final MeshBuilder builder;
  final McItemLayer layer;
  final int at;

  int get _w => layer.pixels.width;
  int get _h => layer.pixels.height;

  double _x(int pixel) => pixel / _w - 0.5;
  double _y(int pixel) => 0.5 - pixel / _h;

  void add() {
    _quad(
      const <double>[
        -0.5, 0.5, _front, 0.5, 0.5, _front, //
        0.5, -0.5, _front, -0.5, -0.5, _front,
      ],
      0,
      0,
      _w,
      _h,
    );
    _quad(
      const <double>[
        0.5, 0.5, _back, -0.5, 0.5, _back, //
        -0.5, -0.5, _back, 0.5, -0.5, _back,
      ],
      _w,
      0,
      0,
      _h,
    );
    for (int y = 0; y < _h; y++) {
      _runs(_w, (int x) => _edge(x, y, 0, -1), (int from, int to) {
        final double x0 = _x(from), x1 = _x(to), top = _y(y);
        _quad(
          <double>[
            x0, top, _back, x1, top, _back, //
            x1, top, _front, x0, top, _front,
          ],
          from,
          y,
          to,
          y + 1,
        );
      });
      _runs(_w, (int x) => _edge(x, y, 0, 1), (int from, int to) {
        final double x0 = _x(from), x1 = _x(to), foot = _y(y + 1);
        _quad(
          <double>[
            x0, foot, _front, x1, foot, _front, //
            x1, foot, _back, x0, foot, _back,
          ],
          from,
          y,
          to,
          y + 1,
        );
      });
    }
    for (int x = 0; x < _w; x++) {
      _runs(_h, (int y) => _edge(x, y, -1, 0), (int from, int to) {
        final double y0 = _y(from), y1 = _y(to), left = _x(x);
        _quad(
          <double>[
            left, y0, _back, left, y0, _front, //
            left, y1, _front, left, y1, _back,
          ],
          x,
          from,
          x + 1,
          to,
        );
      });
      _runs(_h, (int y) => _edge(x, y, 1, 0), (int from, int to) {
        final double y0 = _y(from), y1 = _y(to), right = _x(x + 1);
        _quad(
          <double>[
            right, y0, _front, right, y0, _back, //
            right, y1, _back, right, y1, _front,
          ],
          x,
          from,
          x + 1,
          to,
        );
      });
    }
  }

  bool _edge(int x, int y, int stepX, int stepY) =>
      layer.pixels.alphaAt(x, y) > 0 &&
      layer.pixels.alphaAt(x + stepX, y + stepY) == 0;

  static void _runs(
    int length,
    bool Function(int at) shown,
    void Function(int from, int to) add,
  ) {
    int from = -1;
    for (int i = 0; i <= length; i++) {
      final bool on = i < length && shown(i);
      if (on && from < 0) from = i;
      if (!on && from >= 0) {
        add(from, i);
        from = -1;
      }
    }
  }

  /// Texture places in pixels of the layer.
  void _quad(List<double> corners, int left, int top, int right, int bottom) {
    final double u0 = layer.uv.u(left / _w), u1 = layer.uv.u(right / _w);
    final double v0 = layer.uv.v(top / _h), v1 = layer.uv.v(bottom / _h);
    builder.quad(
      corners,
      <double>[u0, v0, u1, v0, u1, v1, u0, v1],
      colour: layer.colour,
      layer: at,
    );
  }
}
