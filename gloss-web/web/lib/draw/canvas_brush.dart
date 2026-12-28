import 'dart:js_interop';
import 'dart:math' as math;

import 'package:gloss_editor/stage/brush.dart';
import 'package:gloss_editor/stage/stage_pictures.dart';
import 'package:web/web.dart' as web;

/// A picture that a canvas can draw.
final class CanvasPicture implements StagePicture {
  const CanvasPicture(this.source, this.width, this.height);

  CanvasPicture.canvas(web.HTMLCanvasElement canvas)
    : this(canvas, canvas.width.toDouble(), canvas.height.toDouble());

  final web.CanvasImageSource source;

  @override
  final double width;

  @override
  final double height;
}

/// Paints on a 2D canvas. A canvas that gets a new size forgets its settings,
/// so it needs a new brush then.
final class CanvasBrush extends Brush {
  CanvasBrush(
    this._context, {
    required super.viewport,
    required super.palette,
  }) {
    // A stage is the game, which does not mirror with the page.
    _context.direction = 'ltr';
  }

  final web.CanvasRenderingContext2D _context;

  @override
  void save() => _context.save();

  @override
  void restore() => _context.restore();

  @override
  void translate(double x, double y) => _context.translate(x, y);

  @override
  void scale(double x, double y) => _context.scale(x, y);

  @override
  void clipPx(double x, double y, double width, double height) {
    _context
      ..beginPath()
      ..rect(x, y, width, height)
      ..clip();
  }

  @override
  set fill(String color) => _context.fillStyle = color.toJS;

  @override
  set stroke(String color) => _context.strokeStyle = color.toJS;

  @override
  set alpha(double value) => _context.globalAlpha = value;

  @override
  set lineWidth(double value) => _context.lineWidth = value;

  @override
  set smoothing(bool value) => _context.imageSmoothingEnabled = value;

  @override
  void dash(List<double> pattern, {double offset = 0}) {
    _context
      ..setLineDash(
        <JSNumber>[for (final double part in pattern) part.toJS].toJS,
      )
      ..lineDashOffset = offset;
  }

  @override
  void shadow(String color, {double blur = 0, double x = 0, double y = 0}) {
    _context
      ..shadowColor = color
      ..shadowBlur = blur
      ..shadowOffsetX = x
      ..shadowOffsetY = y;
  }

  @override
  void clear() => _context.clearRect(0, 0, widthPx, heightPx);

  @override
  void fillRectPx(double x, double y, double width, double height) =>
      _context.fillRect(x, y, width, height);

  @override
  void strokeRectPx(double x, double y, double width, double height) =>
      _context.strokeRect(x, y, width, height);

  @override
  void roundedRectPx(
    double x,
    double y,
    double width,
    double height,
    double radius, {
    bool stroked = false,
  }) {
    _context
      ..beginPath()
      ..roundRect(x, y, width, height, radius.toJS);
    _finish(stroked);
  }

  @override
  void linePx(double x1, double y1, double x2, double y2) {
    _context
      ..beginPath()
      ..moveTo(x1, y1)
      ..lineTo(x2, y2)
      ..stroke();
  }

  @override
  void circlePx(
    double x,
    double y,
    double radius, {
    double from = 0,
    double to = 2 * math.pi,
    bool stroked = false,
  }) {
    _context
      ..beginPath()
      ..arc(x, y, radius, from, to);
    _finish(stroked);
  }

  void _finish(bool stroked) => stroked ? _context.stroke() : _context.fill();

  @override
  void image(
    StagePicture picture,
    double x,
    double y,
    double width,
    double height, {
    ({double x, double y, double width, double height})? part,
  }) {
    final web.CanvasImageSource source = (picture as CanvasPicture).source;
    if (part == null) {
      _context.drawImage(source, x, y, width, height);
    } else {
      _context.drawImage(
        source,
        part.x,
        part.y,
        part.width,
        part.height,
        x,
        y,
        width,
        height,
      );
    }
  }

  @override
  void setUiFont(double sizePx, {bool bold = false}) => _context.font =
      '${bold ? '600 ' : ''}${sizePx.toStringAsFixed(1)}px '
      'Inter, "Arcane Inter", sans-serif';

  @override
  void setMinecraftFont(
    double sizePx, {
    bool bold = false,
    bool italic = false,
  }) => _context.font =
      '${italic ? 'italic ' : ''}${bold ? 'bold ' : ''}'
      '${sizePx.toStringAsFixed(2)}px Minecraftia, monospace';

  @override
  double measure(String text) => _context.measureText(text).width;

  @override
  void fillTextPx(String text, double x, double y) =>
      _context.fillText(text, x, y);

  @override
  set textAlign(BrushAlign value) => _context.textAlign = value.name;

  @override
  set textBaseline(BrushBaseline value) => _context.textBaseline = value.name;
}
