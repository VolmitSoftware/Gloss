import 'dart:js_interop';
import 'dart:math' as math;

import 'package:block_stage/block_stage.dart';
import 'package:gloss_editor/stage/stage_pictures.dart';
import 'package:gloss_editor/stage/world_controller.dart';
import 'package:gloss_editor/stage/world_pack.dart';
import 'package:web/web.dart' as web;

import '../draw/canvas_brush.dart';
import '../draw/frames.dart';
import '../draw/pictures.dart';

/// Draws a world without WebGL 2: its texts, and the catalog pictures of its
/// figures, from far to near.
final class FlatWorld {
  FlatWorld(this._canvas, this._pictures, this._after);

  final web.HTMLCanvasElement _canvas;
  final BrowserPictures _pictures;
  final void Function(StageFrame frame) _after;
  late final Frames _frames = Frames(_paint);
  late final web.CanvasRenderingContext2D? _ink =
      _canvas.getContext('2d') as web.CanvasRenderingContext2D?;
  WorldController? _world;

  void show(WorldController world) {
    _world = world;
    _frames.ask();
  }

  void dispose() => _frames.dispose();

  bool _paint() {
    final WorldController? world = _world;
    final web.CanvasRenderingContext2D? ink = _ink;
    if (world == null || ink == null || world.widthPx <= 0) return false;
    if (world.time?.call() case final double ticks) world.clock.seek(ticks);
    if (world.rig case final OrbitRig rig) rig.arrive();
    final double density = web.window.devicePixelRatio;
    final StageFrame frame = StageFrame.of(
      world.stage,
      eye: world.rig.eye,
      time: world.clock.ticks,
      width: world.widthPx,
      height: world.heightPx,
    );
    // A new size also clears it.
    _canvas
      ..width = (world.widthPx * density).round()
      ..height = (world.heightPx * density).round();
    ink.imageSmoothingEnabled = false;
    final List<Drawn> drawn = frame.drawn.toList()
      ..sort((Drawn a, Drawn b) => b.distance.compareTo(a.distance));
    for (final Drawn each in drawn) {
      final List<ScreenPoint>? corners = each.corners;
      if (corners == null) continue;
      switch (world.stage[each.key]) {
        case final Figure figure:
          _figure(ink, world, figure, corners, density);
        case final WorldText text:
          _text(ink, world.stage.font, text, corners, density);
        case ParticleSource() || LightBeam() || StageLines() || null:
      }
    }
    _after(frame);
    return false;
  }

  void _figure(
    web.CanvasRenderingContext2D ink,
    WorldController world,
    Figure figure,
    List<ScreenPoint> corners,
    double density,
  ) {
    final String? address = world.pictureOf?.call(figure);
    final StagePicture? picture = address == null
        ? null
        : _pictures.of(address);
    if (picture is! CanvasPicture) return;
    final Iterable<double> xs = corners.map((ScreenPoint p) => p.x);
    final Iterable<double> ys = corners.map((ScreenPoint p) => p.y);
    final double left = xs.reduce(math.min), top = ys.reduce(math.min);
    final double wide = xs.reduce(math.max) - left;
    final double high = ys.reduce(math.max) - top;
    final double scale = math.min(wide / picture.width, high / picture.height);
    final double width = picture.width * scale;
    final double height = picture.height * scale;
    ink
      ..setTransform((density).toJS, 0, 0, density, 0, 0)
      ..globalAlpha = figure.opacity
      ..drawImage(
        picture.source,
        left + (wide - width) / 2,
        top + high - height,
        width,
        height,
      );
  }

  void _text(
    web.CanvasRenderingContext2D ink,
    GameFont font,
    WorldText text,
    List<ScreenPoint> corners,
    double density,
  ) {
    final TextLayout layout = TextLayout.of(
      text.rows,
      font,
      lineWidth: text.lineWidth,
      align: text.align,
    );
    // The plate begins one pixel of the font before the letters.
    final double width = layout.width + 1, height = layout.height + 1;
    final ScreenPoint start = corners[0], right = corners[1];
    final ScreenPoint below = corners[3];
    ink
      ..globalAlpha = 1
      ..setTransform(
        ((right.x - start.x) / width * density).toJS,
        (right.y - start.y) / width * density,
        (below.x - start.x) / height * density,
        (below.y - start.y) / height * density,
        start.x * density,
        start.y * density,
      );
    if (text.plate >>> 24 != 0) {
      ink
        ..fillStyle = _css(text.plate).toJS
        ..fillRect(0, 0, width, height);
    }
    ink.globalAlpha = text.opacity;
    for (final PlacedGlyph placed in layout.glyphs) {
      final double x = placed.x + 1;
      final double y = placed.row * TextLayout.rowHeight + 1;
      if (text.shadow) _letter(ink, placed, x + 1, y + 1, _dark(placed.run));
      _letter(ink, placed, x, y, placed.run.colour);
    }
  }

  static int _dark(TextRun run) =>
      run.shadowColour ?? 0xFF000000 | (run.colour & 0xFCFCFC) >> 2;

  static const double _base = 7;

  void _letter(
    web.CanvasRenderingContext2D ink,
    PlacedGlyph placed,
    double x,
    double y,
    int colour,
  ) {
    final Glyph glyph = placed.glyph;
    ink.fillStyle = _css(colour).toJS;
    if (placed.run.underlined) {
      ink.fillRect(x - 1, y + 8, placed.advance + 1, 1);
    }
    if (placed.run.struck) ink.fillRect(x - 1, y + 3.5, placed.advance + 1, 1);
    if (glyph.empty) return;
    final web.HTMLCanvasElement? sheet = _sheetIn(colour);
    if (sheet == null) return;
    final double left = glyph.uv[0] * sheet.width;
    final double top = glyph.uv[1] * sheet.height;
    void stroke(double at) => ink.drawImage(
      sheet,
      left,
      top,
      glyph.uv[2] * sheet.width - left,
      glyph.uv[3] * sheet.height - top,
      at,
      y + _base - glyph.ascent,
      glyph.width,
      glyph.height,
    );
    stroke(x);
    if (placed.run.bold) stroke(x + glyph.boldBy);
  }

  /// The letters in one colour.
  final Map<int, web.HTMLCanvasElement> _sheets =
      <int, web.HTMLCanvasElement>{};

  web.HTMLCanvasElement? _sheetIn(int colour) {
    if (_sheets[colour] case final web.HTMLCanvasElement known) return known;
    final StagePicture? font = _pictures.of(
      '${WorldPackIndex.effects}/font.png',
    );
    if (font is! CanvasPicture) return null;
    final web.CanvasRenderingContext2D ink =
        openCanvas(font.width.round(), font.height.round())
          ..drawImage(font.source, 0, 0)
          ..globalCompositeOperation = 'source-in'
          ..fillStyle = _css(colour).toJS
          ..fillRect(0, 0, font.width, font.height);
    if (_sheets.length >= 16) _sheets.remove(_sheets.keys.first);
    return _sheets[colour] = ink.canvas;
  }

  static String _css(int argb) =>
      'rgba(${argb >> 16 & 255},${argb >> 8 & 255},${argb & 255},'
      '${(argb >>> 24) / 255})';
}
