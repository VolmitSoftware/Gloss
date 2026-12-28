import 'dart:math' as math;

import 'game_font.dart';

/// Letters that share a style.
final class TextRun {
  const TextRun(
    this.text, {
    this.colour = 0xFFFFFFFF,
    this.bold = false,
    this.italic = false,
    this.underlined = false,
    this.struck = false,
    this.obfuscated = false,
    this.shadowColour,
  });

  final String text;
  final int colour;
  final bool bold;
  final bool italic;
  final bool underlined;
  final bool struck;
  final bool obfuscated;

  /// Null gives a quarter of the colour, as the client does.
  final int? shadowColour;

  @override
  bool operator ==(Object other) =>
      other is TextRun &&
      other.text == text &&
      other.colour == colour &&
      other.bold == bold &&
      other.italic == italic &&
      other.underlined == underlined &&
      other.struck == struck &&
      other.obfuscated == obfuscated &&
      other.shadowColour == shadowColour;

  @override
  int get hashCode => Object.hash(text, colour, bold, italic, underlined);

  TextRun withText(String text) => TextRun(
    text,
    colour: colour,
    bold: bold,
    italic: italic,
    underlined: underlined,
    struck: struck,
    obfuscated: obfuscated,
    shadowColour: shadowColour,
  );
}

enum TextAlign { left, center, right }

/// One letter where it stands, in font pixels from the top left.
final class PlacedGlyph {
  const PlacedGlyph(this.glyph, this.run, this.x, this.row, this.codepoint);

  final Glyph glyph;
  final TextRun run;
  final double x;
  final int row;
  final int codepoint;

  double get advance => glyph.advanceOf(run.bold);
}

/// Text broken into rows and measured with the advances of the client.
final class TextLayout {
  TextLayout._(this.rows, this.width, this.glyphs, this.rowStarts);

  factory TextLayout.of(
    List<List<TextRun>> lines,
    GameFont font, {
    double lineWidth = double.infinity,
    TextAlign align = TextAlign.center,
  }) {
    final List<List<PlacedGlyph>> rows = <List<PlacedGlyph>>[];
    for (final List<TextRun> line in lines) {
      _wrap(line, font, math.max(1, lineWidth), rows);
    }
    double width = 0;
    final List<double> widths = <double>[];
    for (final List<PlacedGlyph> row in rows) {
      // The client counts the width of a line in whole pixels.
      final double wide = row.isEmpty
          ? 0
          : (row.last.x + row.last.advance).ceilToDouble();
      widths.add(wide);
      width = math.max(width, wide);
    }
    final List<PlacedGlyph> glyphs = <PlacedGlyph>[];
    final List<double> starts = <double>[];
    for (int i = 0; i < rows.length; i++) {
      final double start = switch (align) {
        TextAlign.left => 0,
        TextAlign.center => width / 2 - widths[i] / 2,
        TextAlign.right => width - widths[i],
      };
      starts.add(start);
      for (final PlacedGlyph placed in rows[i]) {
        glyphs.add(
          PlacedGlyph(
            placed.glyph,
            placed.run,
            start + placed.x,
            i,
            placed.codepoint,
          ),
        );
      }
    }
    return TextLayout._(
      <TextRow>[
        for (int i = 0; i < rows.length; i++)
          TextRow(
            String.fromCharCodes(<int>[
              for (final PlacedGlyph glyph in rows[i]) glyph.codepoint,
            ]),
            starts[i],
            widths[i],
          ),
      ],
      width,
      glyphs,
      starts,
    );
  }

  static const double rowHeight = 10;

  final List<TextRow> rows;
  final double width;
  final List<PlacedGlyph> glyphs;
  final List<double> rowStarts;

  double get height => rows.length * rowHeight - 1;

  bool get obfuscated =>
      glyphs.any((PlacedGlyph glyph) => glyph.run.obfuscated);

  /// The row and the letter under a place in font pixels, -1 between letters.
  (int row, int column) at(double x, double y) {
    final int row = (y / rowHeight).floor().clamp(0, rows.length - 1);
    int column = 0;
    for (final PlacedGlyph glyph in glyphs) {
      if (glyph.row != row) continue;
      if (x >= glyph.x && x < glyph.x + glyph.advance) return (row, column);
      column++;
    }
    return (row, -1);
  }

  /// Breaks like the client: at the last space that fits, or inside a word
  /// that is too long. The space at a break is dropped.
  static void _wrap(
    List<TextRun> line,
    GameFont font,
    double limit,
    List<List<PlacedGlyph>> rows,
  ) {
    final List<(int, TextRun)> letters = <(int, TextRun)>[
      for (final TextRun run in line)
        for (final int codepoint in run.text.runes) (codepoint, run),
    ];
    int from = 0;
    while (true) {
      final List<PlacedGlyph> row = <PlacedGlyph>[];
      double width = 0;
      int space = -1;
      int at = from;
      int? next;
      for (; at < letters.length; at++) {
        final (int codepoint, TextRun run) = letters[at];
        if (codepoint == 10) {
          next = at + 1;
          break;
        }
        if (codepoint == 32) space = at;
        final Glyph glyph = font.of(codepoint);
        final double advance = glyph.advanceOf(run.bold);
        if (row.isNotEmpty && width + advance > limit) {
          if (space >= from) {
            row.length = space - from;
            next = space + 1;
          } else {
            next = at;
          }
          break;
        }
        row.add(PlacedGlyph(glyph, run, width, 0, codepoint));
        width += advance;
      }
      rows.add(row);
      if (next == null) return;
      from = next;
    }
  }
}

final class TextRow {
  const TextRow(this.text, this.start, this.width);

  final String text;

  /// In font pixels from the left edge of the whole text.
  final double start;
  final double width;
}
