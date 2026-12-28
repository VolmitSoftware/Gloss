import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../image/tile_image.dart';
import 'gl.dart';

/// The textures of a painter by name. They come back by themselves after the
/// graphics card lost them.
final class StageTextures {
  StageTextures(this._gl);

  final Gl _gl;
  final Map<String, _Texture> _known = <String, _Texture>{};

  /// Ticks until a texture used in the last picture shows its next frame.
  double changesIn = double.infinity;

  /// What the last picture asked for and is not there.
  final Set<String> missing = <String>{};

  /// The last picture was drawn without the smaller versions of a texture.
  bool unfinished = false;

  bool _quick = false;
  int _picture = 0;

  Completer<void>? _news;

  /// Ends when another texture comes, or when all come back.
  Future<void> get news => (_news ??= Completer<void>()).future;

  void _tell() {
    _news?.complete();
    _news = null;
  }

  /// Starts a new picture. A [quick] one leaves the smaller versions of new
  /// textures to the next.
  void begin({bool quick = false}) {
    changesIn = double.infinity;
    missing.clear();
    unfinished = false;
    _quick = quick;
    _picture++;
  }

  bool has(String name) => _known.containsKey(name);

  _Texture? _ask(String name) {
    final _Texture? known = _known[name];
    if (known == null) missing.add(name);
    return known;
  }

  /// The first frame of what a picture needs, or null when it is not there yet.
  TileImage? ask(String name) => _ask(name)?.strip.frames.first;

  TileImage? operator [](String name) => _known[name]?.strip.frames.first;

  void put(String name, TileImage image) =>
      putStrip(name, TileStrip.still(image));

  void putStrip(String name, TileStrip strip) {
    remove(name);
    _known[name] = _Texture(strip);
    _tell();
  }

  void remove(String name) => _gl.deleteTexture(_known.remove(name)?.texture);

  /// Binds a texture for the shaders that read tiles, or says that it is not
  /// there yet.
  bool bind(Program program, String name, double time) {
    final _Texture? known = _ask(name);
    if (known == null) return false;
    _gl.activeTexture(Gl.TEXTURE0);
    final TileImage first = known.strip.frames.first;
    final bool whole = known.bind(_gl, time, _quick ? _picture : null);
    if (!whole) unfinished = true;
    final double next = known.strip.changesIn(time);
    if (next < changesIn) changesIn = next;
    program
      ..number('uLevels', whole ? first.levelCount.toDouble() : 0)
      ..number('uInside', first.repeats ? 0 : 1)
      ..number('uSmooth', first.smooth ? 1 : 0);
    return true;
  }

  /// Binds a texture to the unit that is active.
  bool bindPlain(String name, double time) {
    final _Texture? known = _ask(name);
    known?.bind(_gl, time);
    return known != null;
  }

  void forget() {
    for (final _Texture known in _known.values) {
      known.forget();
    }
    _tell();
  }

  void dispose() {
    for (final _Texture known in _known.values) {
      _gl.deleteTexture(known.texture);
    }
    _known.clear();
  }
}

final class _Texture {
  _Texture(this.strip)
    : _levels = List<List<Uint8List>?>.filled(strip.frames.length, null);

  final TileStrip strip;
  final List<List<Uint8List>?> _levels;
  web.WebGLTexture? texture;
  int _shown = -1;

  /// The quick picture that got it without its smaller versions.
  int? _half;

  void forget() {
    texture = null;
    _shown = -1;
    _half = null;
  }

  /// Whether its smaller versions are there too. They are left out for the
  /// first [quick] picture that shows it.
  bool bind(Gl gl, double time, [int? quick]) {
    final int index = strip.frameAt(time);
    final web.WebGLTexture? known = texture;
    if (known == null) {
      _create(gl);
    } else {
      gl.bindTexture(Gl.TEXTURE_2D, known);
    }
    final TileImage image = strip.frames[index];
    if (strip.frames.length > 1) {
      if (_shown == index) return true;
      _send(
        gl,
        image,
        0,
        _levels[index] ??= <Uint8List>[image.multiplied(), ...image.smaller()],
      );
    } else if (_shown != index) {
      _send(gl, image, 0, <Uint8List>[image.multiplied()]);
      if (quick != null && image.levelCount > 0) {
        _half = quick;
      } else {
        _send(gl, image, 1, image.smaller());
      }
    } else if (_half != null && _half != quick) {
      _half = null;
      _send(gl, image, 1, image.smaller());
    }
    _shown = index;
    return _half == null;
  }

  static void _send(Gl gl, TileImage image, int from, List<Uint8List> levels) {
    for (final (int i, Uint8List pixels) in levels.indexed) {
      gl.texSubImage2D(
        Gl.TEXTURE_2D,
        from + i,
        0,
        0,
        (image.width >> from + i).toJS,
        (image.height >> from + i).toJS,
        Gl.RGBA.toJS,
        Gl.UNSIGNED_BYTE,
        pixels.toJS,
      );
    }
  }

  void _create(Gl gl) {
    final TileImage image = strip.frames.first;
    texture = gl.createTexture();
    final int wrap = image.repeats ? Gl.REPEAT : Gl.CLAMP_TO_EDGE;
    gl
      ..bindTexture(Gl.TEXTURE_2D, texture)
      ..texStorage2D(
        Gl.TEXTURE_2D,
        image.levelCount + 1,
        Gl.RGBA8,
        image.width,
        image.height,
      )
      ..texParameteri(
        Gl.TEXTURE_2D,
        Gl.TEXTURE_MIN_FILTER,
        Gl.LINEAR_MIPMAP_LINEAR,
      )
      ..texParameteri(Gl.TEXTURE_2D, Gl.TEXTURE_MAG_FILTER, Gl.LINEAR)
      ..texParameteri(Gl.TEXTURE_2D, Gl.TEXTURE_WRAP_S, wrap)
      ..texParameteri(Gl.TEXTURE_2D, Gl.TEXTURE_WRAP_T, wrap);
  }
}

/// Width, height and pixels of an image file, as [TileImage] takes them.
Future<(int, int, Uint8List)> loadPixels(String url) async {
  final web.HTMLImageElement image = web.HTMLImageElement()
    ..crossOrigin = 'anonymous'
    ..src = url;
  await image.decode().toDart;
  return pixelsOf(image, image.naturalWidth, image.naturalHeight);
}

(int, int, Uint8List) pixelsOf(
  web.CanvasImageSource source,
  int width,
  int height,
) {
  final web.HTMLCanvasElement canvas = web.HTMLCanvasElement()
    ..width = width
    ..height = height;
  final web.CanvasRenderingContext2D ink =
      canvas.getContext(
              '2d',
              <String, Object>{'willReadFrequently': true}.jsify(),
            )!
            as web.CanvasRenderingContext2D
        ..drawImage(source, 0, 0);
  final JSUint8ClampedArray data = ink.getImageData(0, 0, width, height).data;
  return (width, height, Uint8List.sublistView(data.toDart));
}
