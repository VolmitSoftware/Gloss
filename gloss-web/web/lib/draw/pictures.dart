import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:gloss_editor/host/app_files.dart';
import 'package:gloss_editor/logic/viewport_math.dart';
import 'package:gloss_editor/stage/brush.dart';
import 'package:gloss_editor/stage/stage_palette.dart';
import 'package:gloss_editor/stage/stage_pictures.dart';
import 'package:gloss_editor/state/editor_store.dart' show HuiBackdropMode;
import 'package:gloss_editor/state/notifier.dart';
import 'package:web/web.dart' as web;

import 'canvas_brush.dart';

/// Loads a picture and waits until it can be drawn.
Future<web.HTMLImageElement> decodePicture(
  AppFiles files,
  String address,
) async {
  final web.HTMLImageElement image = web.HTMLImageElement()
    ..decoding = 'async'
    ..src = address.startsWith(RegExp('data:|blob:'))
        ? address
        : await files.picture(address);
  await image.decode().toDart;
  return image;
}

web.CanvasRenderingContext2D openCanvas(int width, int height) =>
    (web.HTMLCanvasElement()
              ..width = width
              ..height = height)
            .getContext('2d')!
        as web.CanvasRenderingContext2D;

final class BrowserPictures implements StagePictures {
  BrowserPictures(this._files);

  final AppFiles _files;
  final _Ready _ready = _Ready();
  final Map<String, CanvasPicture> _loaded = <String, CanvasPicture>{};
  final Set<String> _loading = <String>{};
  final Set<String> _failed = <String>{};

  /// In both of them the one that was used longest ago comes first.
  final Map<String, CanvasPicture> _pixels = <String, CanvasPicture>{};
  final Map<String, CanvasPicture> _drawn = <String, CanvasPicture>{};

  @override
  Listenable get ready {
    if (_letters == null) unawaited(_letters = _loadLetters());
    return _ready;
  }

  @override
  bool get waiting => !_hasLetters || _loading.isNotEmpty;

  /// A canvas paints with another font until the one of the game is there, and
  /// nothing tells it when that is.
  Future<void>? _letters;
  bool _hasLetters = false;

  Future<void> _loadLetters() async {
    try {
      await web.document.fonts.load('16px Minecraftia').toDart;
    } on Object {
      // The other font stays then.
    }
    _hasLetters = true;
    _drawn.clear();
    _ready.tell();
  }

  @override
  StagePicture? of(String address) {
    if (address.isEmpty) return null;
    final CanvasPicture? loaded = _loaded[address];
    if (loaded == null && !_failed.contains(address) && _loading.add(address)) {
      unawaited(_load(address));
    }
    return loaded;
  }

  @override
  bool failed(String address) => _failed.contains(address);

  Future<void> _load(String address) async {
    try {
      final web.HTMLImageElement image = await decodePicture(_files, address);
      _loaded[address] = CanvasPicture(
        image,
        image.naturalWidth.toDouble(),
        image.naturalHeight.toDouble(),
      );
      // What was painted meanwhile has a gap where this one belongs.
      _drawn.clear();
    } on Object {
      _failed.add(address);
    }
    _loading.remove(address);
    _ready.tell();
  }

  @override
  StagePicture pixels(
    String key,
    int width,
    int height,
    int Function(int x, int y) argb,
  ) {
    final CanvasPicture? kept = _pixels.remove(key);
    if (kept != null) return _pixels[key] = kept;
    final Uint8ClampedList rgba = Uint8ClampedList(width * height * 4);
    for (int pixel = 0; pixel < width * height; pixel++) {
      final int color = argb(pixel % width, pixel ~/ width);
      if ((color >> 24) & 0xFF < 255) continue;
      rgba
        ..[pixel * 4] = (color >> 16) & 0xFF
        ..[pixel * 4 + 1] = (color >> 8) & 0xFF
        ..[pixel * 4 + 2] = color & 0xFF
        ..[pixel * 4 + 3] = 255;
    }
    final web.CanvasRenderingContext2D context = openCanvas(width, height)
      ..putImageData(web.ImageData(rgba.toJS, width), 0, 0);
    final CanvasPicture picture = CanvasPicture.canvas(context.canvas);
    if (_pixels.length >= huiSpriteCacheCapacity) {
      _pixels.remove(_pixels.keys.first);
    }
    return _pixels[key] = picture;
  }

  @override
  StagePicture drawn(
    String key,
    double width,
    double height,
    void Function(Brush brush) paint,
  ) {
    final CanvasPicture? kept = _drawn.remove(key);
    if (kept != null) return _drawn[key] = kept;
    final ({int width, int height}) size = _size(width, height);
    final web.CanvasRenderingContext2D context = openCanvas(
      size.width,
      size.height,
    )..scale(size.width / width, size.height / height);
    paint(
      CanvasBrush(
        context,
        viewport: HuiViewport(widthPx: width, heightPx: height),
        palette: StagePalette.resolve(HuiBackdropMode.dark, pageIsLight: false),
      ),
    );
    if (_drawn.length >= huiSpriteCacheCapacity) {
      _drawn.remove(_drawn.keys.first);
    }
    return _drawn[key] = CanvasPicture.canvas(context.canvas);
  }

  static ({int width, int height}) _size(double width, double height) {
    final double fit = <double>[
      1,
      huiSpriteMaxEdgePx / math.max(width, height),
      math.sqrt(huiSpriteMaxPixels / (width * height)),
    ].reduce(math.min);
    return (
      width: math.max(1, (width * fit).ceil()),
      height: math.max(1, (height * fit).ceil()),
    );
  }
}

final class _Ready extends ChangeNotifier {
  void tell() => notifyListeners();
}
