/// Text of the game on a canvas: the letters of one pixel size, bold and
/// slanted ones, lines under and through them.
library;

import 'dart:math' as math;

import '../logic/mc_text.dart';
import 'brush.dart';

/// Advance of a standard Minecraft glyph, in font pixels (5 px + 1 px gap).
const double huiGlyphAdvancePixels = 6;

/// Distance from the baseline to the centre of the 8 px glyph cell, in font
/// pixels: 7 px sit above the baseline and 1 px below.
const double huiBaselineOffsetPixels = 3;

/// Calibrates the Minecraftia webfont so one Minecraft pixel maps to a known
/// number of CSS pixels regardless of the font's internal em size.
final class McFontMetrics {
  McFontMetrics();

  /// CSS pixels of glyph advance per font-size unit, for one Minecraft pixel.
  /// The fallback assumes a 1 em = 8 font-pixel design, which is what
  /// Minecraft-Regular.ttf uses.
  double _pixelsPerFontUnit = 1 / 8;
  bool _calibrated = false;

  /// Single-glyph advances, keyed by font plus glyph. Bold runs are drawn one
  /// glyph at a time, and `measureText` per glyph per frame is not free.
  final Map<String, double> _glyphWidths = <String, double>{};

  /// Advance of one [glyph] at the font currently set on [brush]. [fontKey] must
  /// identify that font, since the cache cannot see it.
  double glyphWidth(Brush brush, String glyph, String fontKey) {
    final String key = '$fontKey|$glyph';
    final double? cached = _glyphWidths[key];
    if (cached != null) return cached;
    final double width = brush.measure(glyph);
    if (_glyphWidths.length >= 512) _glyphWidths.clear();
    _glyphWidths[key] = width;
    return width;
  }

  /// Measures some letters to find the font size at which one Minecraft pixel
  /// is one pixel. Only the first measure that works counts.
  void calibrate(Brush brush) {
    if (_calibrated) return;
    const String sample = 'AAAAAAAAAA';
    const double probe = 200;
    brush.save();
    brush.setMinecraftFont(probe);
    final double width = brush.measure(sample);
    brush.restore();
    if (!width.isFinite || width <= 0) return;
    final double pixels =
        width / (sample.length * huiGlyphAdvancePixels) / probe;
    if (!pixels.isFinite || pixels <= 0) return;
    _pixelsPerFontUnit = pixels;
    _calibrated = true;
  }

  /// Font size that renders one Minecraft pixel at [pixelSizePx] CSS pixels.
  double fontSizeFor(double pixelSizePx) => pixelSizePx / _pixelsPerFontUnit;
}

/// Draws the runs of a line with one brush at one size.
final class TextPen {
  TextPen(this._brush, this._font, this.pixel) {
    _font.calibrate(_brush);
    _size = _font.fontSizeFor(pixel);
  }

  final Brush _brush;
  final McFontMetrics _font;

  /// CSS pixels of one pixel of the font.
  final double pixel;
  late final double _size;

  double widthOf(McSpan span) {
    _brush.setMinecraftFont(_size, italic: span.italic);
    // The game widens every letter of a bold run by one pixel, not the run as
    // a whole.
    return _brush.measure(span.text) +
        (span.bold ? pixel * span.text.runes.length : 0);
  }

  /// Draws a run whose [width] is what [widthOf] says. [tick] moves letters
  /// that the game scrambles.
  void run(
    McSpan span, {
    required double x,
    required double baseline,
    required double width,
    required int tick,
    int? color,
  }) {
    final String text = span.obfuscated
        ? scrambled(span.text, tick)
        : span.text;
    _brush
      ..setMinecraftFont(_size, italic: span.italic)
      ..fill = mcColorCss(color ?? span.color);
    if (span.bold) {
      _bold(text, x, baseline, italic: span.italic);
    } else {
      _brush.fillTextPx(text, x, baseline);
    }
    if (span.underlined) {
      _brush.fillRectPx(x, baseline + pixel, width, pixel);
    }
    if (span.strikethrough) {
      _brush.fillRectPx(
        x,
        baseline - huiBaselineOffsetPixels * pixel,
        width,
        pixel,
      );
    }
  }

  /// The game draws a bold letter twice, one pixel apart. The widening is per
  /// letter, so the run cannot be drawn in one go without falling short of its
  /// own width.
  void _bold(String text, double x, double baseline, {required bool italic}) {
    final String font = '${_size.toStringAsFixed(2)}|$italic';
    double at = x;
    for (final int rune in text.runes) {
      final String letter = String.fromCharCode(rune);
      _brush
        ..fillTextPx(letter, at, baseline)
        ..fillTextPx(letter, at + pixel, baseline);
      at += _font.glyphWidth(_brush, letter, font) + pixel;
    }
  }
}

/// Other letters in the place of [text] for the game tick [tick], each about
/// as wide as the one it stands for. The same tick gives the same letters,
/// so the shadow fits.
String scrambled(String text, int tick) {
  final math.Random random = math.Random(tick * 31 + text.length);
  final StringBuffer letters = StringBuffer();
  for (final int rune in text.runes) {
    final String letter = String.fromCharCode(rune);
    final String alike = _alike.firstWhere(
      (String group) => group.contains(letter),
      orElse: () => '',
    );
    letters.write(alike.isEmpty ? letter : alike[random.nextInt(alike.length)]);
  }
  return '$letters';
}

/// Letters of the game's font by their width.
const List<String> _alike = <String>[
  'ABCDEFGHJKLMNOPQRSTUVWXYZ0123456789abcdeghjmnopqrsuvwxyz#?/&+-=_',
  'fk<>(){}*"',
  'It[]',
  'l`',
  'i!.,:;|\'',
];
