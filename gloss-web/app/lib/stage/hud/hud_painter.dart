import 'dart:math' as math;

import 'package:image/image.dart' as img;

import '../brush.dart';
import '../stage_pictures.dart';
import 'hud_font.dart';
import 'hud_glyphs.dart';
import 'hud_mark.dart';
import 'hud_pack.dart';
import 'hud_text.dart';

/// Paints the player's screen. Everything stands on whole pixels of the game,
/// and one of those is a whole number of pixels of the screen.
final class HudPainter {
  HudPainter(this.pack);

  final HudPack pack;
  StagePictures get _pictures => pack.pictures;

  /// `Window.calculateScale`: the largest whole scale that leaves 320 by 240,
  /// in CSS pixels. [asked] is the setting of the player, 0 for Auto.
  static double scaleFor(
    double width,
    double height,
    double density, {
    int asked = 0,
  }) {
    final double across = width * density, down = height * density;
    int scale = 1;
    while (scale != asked &&
        across / (scale + 1) >= 320 &&
        down / (scale + 1) >= 240) {
      scale++;
    }
    return scale / density;
  }

  void paintMarks(
    Brush brush,
    Iterable<HudMark> marks,
    HudFont font,
    double gui,
  ) {
    brush
      ..save()
      ..smoothing = false
      ..scale(gui, gui);
    for (final HudMark mark in marks) {
      switch (mark) {
        case final HudFill fill:
          _fill(brush, fill);
        case final HudImage image:
          _image(brush, image);
        case final HudPicture mark:
          if (_pictureOf(mark) case final StagePicture picture) {
            brush.image(
              picture,
              mark.x.toDouble(),
              mark.y.toDouble(),
              mark.width.toDouble(),
              mark.height.toDouble(),
            );
          }
        case final HudWords words:
          _words(brush, words, font);
        case HudCrop(:final int x, :final int y):
          brush
            ..save()
            ..clipPx(
              x.toDouble(),
              y.toDouble(),
              mark.width.toDouble(),
              mark.height.toDouble(),
            );
        case HudUncrop():
          brush.restore();
      }
    }
    brush.restore();
  }

  StagePicture? _pictureOf(HudPicture mark) {
    final int? tint = mark.tint;
    if (tint == null || tint == 0xFFFFFF) return _pictures.of(mark.address);
    final img.Image? pixels = HudGlyphs.pixelsOf(mark.address);
    return pixels == null ? null : _dyed(pixels, tint);
  }

  /// All of [source], or the cell of [width] pixels at [left], in the colour
  /// [tint].
  StagePicture _dyed(img.Image source, int tint, {int left = 0, int? width}) =>
      _pictures.pixels(
        'dyed:${identityHashCode(source)}:$left:$tint',
        width ?? source.width,
        source.height,
        (int x, int y) => _times(source.getPixel(left + x, y), tint),
      );

  /// One sprite alone, in the corner of a picture of its own.
  void paintSprite(Brush brush, String name, double gui) {
    brush
      ..save()
      ..smoothing = false
      ..scale(gui, gui);
    _image(brush, HudImage(name, 0, 0));
    brush.restore();
  }

  static String _css(int argb, [double alpha = 1]) {
    final int own = argb >>> 24;
    final int opacity = (own * alpha).round();
    final String color = (argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0');
    return opacity >= 255
        ? '#$color'
        : '#$color${opacity.toRadixString(16).padLeft(2, '0')}';
  }

  static void _fill(Brush brush, HudFill fill) {
    final int? below = fill.below;
    if (below == null) {
      brush
        ..fill = _css(fill.color)
        ..fillRectPx(
          fill.x.toDouble(),
          fill.y.toDouble(),
          fill.width.toDouble(),
          fill.height.toDouble(),
        );
      return;
    }
    // One band for each step that 8 bits can show.
    int part(int color, int shift) => color >>> shift & 0xFF;
    int steps = 1;
    for (final int shift in const <int>[0, 8, 16, 24]) {
      steps = math.max(
        steps,
        (part(below, shift) - part(fill.color, shift)).abs() + 1,
      );
    }
    steps = math.min(steps, fill.height);
    for (int i = 0; i < steps; i++) {
      final double share = steps == 1 ? 0 : i / (steps - 1);
      int color = 0;
      for (final int shift in const <int>[0, 8, 16, 24]) {
        final int from = part(fill.color, shift);
        color |= (from + (part(below, shift) - from) * share).round() << shift;
      }
      final int top = fill.height * i ~/ steps;
      brush
        ..fill = _css(color)
        ..fillRectPx(
          fill.x.toDouble(),
          (fill.y + top).toDouble(),
          fill.width.toDouble(),
          (fill.height * (i + 1) ~/ steps - top).toDouble(),
        );
    }
  }

  void _image(Brush brush, HudImage mark) {
    final HudSprite? sprite = pack.sprite(mark.sprite);
    if (sprite == null) return;
    if (mark.tint case final int tint) return _tinted(brush, mark, tint);
    final StagePicture? sheet = pack.sheet;
    if (sheet == null) return;
    if (mark.alpha < 1) {
      brush
        ..save()
        ..alpha = mark.alpha;
    }
    if (sprite.border != null) {
      _grown(brush, sheet, sprite, mark);
    } else if ((mark.width, mark.height) case (
      final int width,
      final int height,
    )) {
      _part(
        brush,
        sheet,
        sprite,
        0,
        0,
        sprite.width,
        sprite.height,
        mark.x,
        mark.y,
        across: width,
        down: height,
      );
    } else {
      _part(
        brush,
        sheet,
        sprite,
        0,
        mark.top,
        mark.cut ?? sprite.width,
        mark.height ?? sprite.height - mark.top,
        mark.x,
        mark.y,
      );
    }
    if (mark.alpha < 1) brush.restore();
  }

  static void _part(
    Brush brush,
    StagePicture sheet,
    HudSprite sprite,
    int left,
    int top,
    int width,
    int height,
    int x,
    int y, {
    int? across,
    int? down,
  }) {
    if (width <= 0 || height <= 0) return;
    brush.image(
      sheet,
      x.toDouble(),
      y.toDouble(),
      (across ?? width).toDouble(),
      (down ?? height).toDouble(),
      part: (
        x: (sprite.x + left).toDouble(),
        y: (sprite.y + top).toDouble(),
        width: width.toDouble(),
        height: height.toDouble(),
      ),
    );
  }

  /// `GuiGraphicsExtractor.blitNineSlicedSprite`: the corners stay, the edges
  /// and the middle are repeated or stretched.
  static void _grown(
    Brush brush,
    StagePicture sheet,
    HudSprite sprite,
    HudImage mark,
  ) {
    final int width = mark.width ?? sprite.width;
    final int height = mark.height ?? sprite.height;
    final ({int left, int top, int right, int bottom}) border = sprite.border!;
    final int left = math.min(border.left, width ~/ 2);
    final int right = math.min(border.right, width ~/ 2);
    final int top = math.min(border.top, height ~/ 2);
    final int bottom = math.min(border.bottom, height ~/ 2);
    final List<(int, int, int, int)> columns = <(int, int, int, int)>[
      (0, left, 0, left),
      (left, sprite.width - left - right, left, width - left - right),
      (sprite.width - right, right, width - right, right),
    ];
    final List<(int, int, int, int)> rows = <(int, int, int, int)>[
      (0, top, 0, top),
      (top, sprite.height - top - bottom, top, height - top - bottom),
      (sprite.height - bottom, bottom, height - bottom, bottom),
    ];
    for (final (int fromY, int tall, int toY, int down) in rows) {
      for (final (int fromX, int wide, int toX, int across) in columns) {
        if (wide <= 0 || tall <= 0) continue;
        if (sprite.stretches && across > 0 && down > 0) {
          _part(
            brush,
            sheet,
            sprite,
            fromX,
            fromY,
            wide,
            tall,
            mark.x + toX,
            mark.y + toY,
            across: across,
            down: down,
          );
          continue;
        }
        for (int y = 0; y < down; y += tall) {
          for (int x = 0; x < across; x += wide) {
            _part(
              brush,
              sheet,
              sprite,
              fromX,
              fromY,
              math.min(wide, across - x),
              math.min(tall, down - y),
              mark.x + toX + x,
              mark.y + toY + y,
            );
          }
        }
      }
    }
  }

  void _tinted(Brush brush, HudImage mark, int tint) {
    final img.Image? pixels = pack.pixelsOf(mark.sprite);
    if (pixels == null) return;
    final StagePicture picture = _pictures.pixels(
      'hud:${mark.sprite}:$tint',
      pixels.width,
      pixels.height,
      (int x, int y) => _times(pixels.getPixel(x, y), tint),
    );
    brush.image(
      picture,
      mark.x.toDouble(),
      mark.y.toDouble(),
      picture.width,
      picture.height,
    );
  }

  void _words(Brush brush, HudWords words, HudFont font) {
    final bool moved = words.scale != 1;
    final double x = moved ? 0 : words.x.toDouble();
    final double y = moved ? 0 : words.y.toDouble();
    if (moved) {
      brush
        ..save()
        ..translate(words.x.toDouble(), words.y.toDouble())
        ..scale(words.scale, words.scale);
    }
    if (words.shadow) _stroke(brush, words, font, x, y, shaded: true);
    _stroke(brush, words, font, x, y, shaded: false);
    if (moved) brush.restore();
  }

  void _stroke(
    Brush brush,
    HudWords words,
    HudFont font,
    double x,
    double y, {
    required bool shaded,
  }) {
    int roll = words.tick * 31;
    for (final HudRun run in words.line.runs) {
      final double start = x;
      if (run.marked && !shaded) {
        brush
          ..fill = _css(0xB3402A66, words.alpha)
          ..fillRectPx(x - 1, y - 1, font.widthOfRun(run) + 1, 10);
      }
      if (run.marked && shaded) {
        x += font.widthOfRun(run);
        continue;
      }
      final int shown = shaded ? run.color >> 2 & 0x3F3F3F : run.color;
      final String color = _css(0xFF000000 | shown, words.alpha);
      brush.fill = color;
      for (final int rune in run.text.runes) {
        HudGlyph glyph = font.inRun(rune, run);
        if (run.scrambles) {
          roll = roll * 1103515245 + 12345 & 0x7FFFFFFF;
          glyph = font.scrambled(glyph, roll >> 8);
        }
        final double set = shaded ? glyph.offset : 0;
        if (glyph.cell case final HudCell cell) {
          _cell(brush, cell, x + set, y + set, words.alpha, shown);
          if (run.bold) {
            _cell(brush, cell, x + set + 1, y + set, words.alpha, shown);
          }
          brush.fill = color;
          x += glyph.advanceOf(run);
          continue;
        }
        _letter(brush, glyph, x + set, y + set, italic: run.italic);
        if (run.bold) {
          _letter(
            brush,
            glyph,
            x + set + glyph.offset,
            y + set,
            italic: run.italic,
          );
        }
        x += glyph.advanceOf(run);
      }
      final double set = shaded ? 1 : 0;
      // The first letter of a line has its stroke from a pixel further left.
      final double from = identical(run, words.line.runs.first) ? 1 : 0;
      final double wide = x - start + from;
      if (run.struck) {
        brush.fillRectPx(start - from + set, y + 3.5 + set, wide, 1);
      }
      if (run.underlined) {
        brush.fillRectPx(start - from + set, y + 8 + set, wide, 1);
      }
    }
  }

  /// A picture between the letters. It takes their colour as well.
  void _cell(
    Brush brush,
    HudCell cell,
    double x,
    double y,
    double alpha,
    int tint,
  ) {
    final StagePicture? picture;
    final ({double x, double y, double width, double height})? part;
    if (tint == 0xFFFFFF) {
      picture = _pictures.of(cell.address);
      part = (
        x: cell.left.toDouble(),
        y: 0,
        width: cell.width.toDouble(),
        height: cell.height.toDouble(),
      );
    } else {
      picture = _dyed(cell.source, tint, left: cell.left, width: cell.width);
      part = null;
    }
    if (picture == null) return;
    if (alpha < 1) {
      brush
        ..save()
        ..alpha = alpha;
    }
    brush.image(
      picture,
      x,
      y + cell.down,
      cell.width * cell.scale,
      cell.height * cell.scale,
      part: part,
    );
    if (alpha < 1) brush.restore();
  }

  static int _times(img.Pixel pixel, int tint) {
    int channel(num value, int shift) =>
        (value * (tint >> shift & 0xFF) / 255).round() << shift;
    return pixel.a.toInt() << 24 |
        channel(pixel.r, 16) |
        channel(pixel.g, 8) |
        channel(pixel.b, 0);
  }

  static void _letter(
    Brush brush,
    HudGlyph glyph,
    double x,
    double y, {
    required bool italic,
  }) {
    if (glyph.letter case final String letter) {
      brush
        ..setMinecraftFont(8, italic: italic)
        ..fillTextPx(letter, x, y + 7);
      return;
    }
    for (final HudInk ink in glyph.ink) {
      if (!italic) {
        brush.fillRectPx(x + ink.x, y + ink.y, ink.width, ink.height);
        continue;
      }
      // The client leans the cell: a pixel to the right at its top, one to the
      // left at its foot. A step for each row keeps the pixels whole.
      for (double row = 0; row < ink.height; row++) {
        final double at = ink.y + row;
        brush.fillRectPx(
          x + ink.x + 1 - .25 * at,
          y + at,
          ink.width,
          math.min(1, ink.height - row),
        );
      }
    }
  }
}
