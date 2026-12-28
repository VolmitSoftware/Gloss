import 'dart:math' as math;

import '../logic/hui_geometry.dart';
import '../logic/viewport_math.dart';
import 'stage_palette.dart';
import 'stage_pictures.dart';

enum BrushAlign { left, center, right }

enum BrushBaseline { alphabetic, top, middle, bottom }

/// Paints one picture. Methods with `Px` in the name and sizes take CSS pixels
/// from the top left corner; the others take blocks of [viewport], y up.
///
/// The host has the drawing calls. What is made of them stands here, so that
/// every picture and every test does the same.
abstract class Brush {
  Brush({required this.viewport, required this.palette});

  /// Where the blocks lie on the picture. A painter with a camera sets it
  /// first.
  HuiViewport viewport;

  StagePalette palette;

  /// How many pixels of the screen lie in one CSS pixel.
  double density = 1;

  double get widthPx => viewport.widthPx;

  double get heightPx => viewport.heightPx;

  double sx(double blockX) => viewport.worldToScreenX(blockX);

  double sy(double blockY) => viewport.worldToScreenY(blockY);

  double px(double blocks) => viewport.blocksToPixels(blocks);

  double blocks(double pixels) => viewport.pixelsToBlocks(pixels);

  void save();

  void restore();

  void translate(double x, double y);

  void scale(double x, double y);

  /// Keeps everything until [restore] inside the rectangle.
  void clipPx(double x, double y, double width, double height);

  set fill(String color);

  set stroke(String color);

  set alpha(double value);

  set lineWidth(double value);

  /// Off for pixel art.
  set smoothing(bool value);

  /// An empty pattern draws whole lines.
  void dash(List<double> pattern, {double offset = 0});

  /// Falls from everything drawn until [restore].
  void shadow(String color, {double blur = 0, double x = 0, double y = 0});

  void clear();

  void fillRectPx(double x, double y, double width, double height);

  void strokeRectPx(double x, double y, double width, double height);

  void roundedRectPx(
    double x,
    double y,
    double width,
    double height,
    double radius, {
    bool stroked = false,
  });

  void linePx(double x1, double y1, double x2, double y2);

  /// A circle, or the part of one between two angles in radians.
  void circlePx(
    double x,
    double y,
    double radius, {
    double from = 0,
    double to = 2 * math.pi,
    bool stroked = false,
  });

  /// [part] is in pixels of the picture and is the whole of it when null.
  void image(
    StagePicture picture,
    double x,
    double y,
    double width,
    double height, {
    ({double x, double y, double width, double height})? part,
  });

  void setUiFont(double sizePx, {bool bold = false});

  void setMinecraftFont(
    double sizePx, {
    bool bold = false,
    bool italic = false,
  });

  /// The width of [text] in the font that is set.
  double measure(String text);

  void fillTextPx(String text, double x, double y);

  set textAlign(BrushAlign value);

  set textBaseline(BrushBaseline value);

  void fillAll(String color) {
    fill = color;
    fillRectPx(0, 0, widthPx, heightPx);
  }

  void fillWorldRect(HuiRect rect) =>
      fillRectPx(sx(rect.left), sy(rect.top), px(rect.w), px(rect.h));

  /// [inset] grows the outline by that many pixels.
  void strokeWorldRect(HuiRect rect, {double inset = 0}) {
    final double left = _crisp(sx(rect.left) - inset);
    final double top = _crisp(sy(rect.top) - inset);
    strokeRectPx(
      left,
      top,
      _crisp(sx(rect.right) + inset) - left,
      _crisp(sy(rect.bottom) + inset) - top,
    );
  }

  void horizontalRule(double blockY) {
    final double y = _crisp(sy(blockY));
    linePx(0, y, widthPx, y);
  }

  void verticalRule(double blockX) {
    final double x = _crisp(sx(blockX));
    linePx(x, 0, x, heightPx);
  }

  void dot(double blockX, double blockY, double radiusPx) =>
      circlePx(sx(blockX), sy(blockY), radiusPx);

  void ring(double blockX, double blockY, double radiusPx) =>
      circlePx(sx(blockX), sy(blockY), radiusPx, stroked: true);

  void crosshair(double blockX, double blockY, double armPx) {
    final double x = _crisp(sx(blockX));
    final double y = _crisp(sy(blockY));
    linePx(x - armPx, y, x + armPx, y);
    linePx(x, y - armPx, x, y + armPx);
  }

  /// A small label. Answers its width, so that several can stand in a row.
  double chip(
    String text,
    double x,
    double y, {
    required String color,
    double fontSize = 10.5,
    bool bold = true,
    String? background,
    bool alignRight = false,
  }) {
    const double padX = 5;
    save();
    setUiFont(fontSize, bold: bold);
    textAlign = BrushAlign.left;
    textBaseline = BrushBaseline.middle;
    final double width = measure(text) + padX * 2;
    final double height = fontSize + 8;
    final double left = alignRight ? x - width : x;
    fill = background ?? palette.labelBackground;
    roundedRectPx(left, y - height / 2, width, height, 4);
    fill = color;
    fillTextPx(text, left + padX, y + 0.5);
    restore();
    return width;
  }

  /// Cuts [text] to [maxWidthPx] in the font that is set.
  String ellipsize(String text, double maxWidthPx) {
    if (maxWidthPx <= 0) return '';
    if (measure(text) <= maxWidthPx) return text;
    int low = 0;
    int high = text.length;
    while (low < high) {
      final int middle = (low + high + 1) ~/ 2;
      if (measure('${text.substring(0, middle)}...') <= maxWidthPx) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return '${text.substring(0, low)}...';
  }

  /// Half a pixel in, so that a thin line does not cover two of them.
  static double _crisp(double value) => value.roundToDouble() + 0.5;
}
