import '../math/seeded.dart';
import '../mesh/mesh.dart';
import 'game_font.dart';
import 'text_layout.dart';

/// Size of a font pixel in blocks.
const double fontPixel = 0.025;

/// Turns a layout into quads, in blocks. Its top left corner lies at [originX]
/// and [originY], given in font pixels with y upwards.
///
/// Everything above layer 0 is ink, which the opacity of a text thins. The
/// layers keep plate, shadow, letters and strokes apart however far away
/// the eye is.
Map<String, Mesh> textMeshes(
  TextLayout layout,
  GameFont font, {
  required int plate,
  required bool shadow,
  required List<double> plateRect,
  int scramble = 0,
  required double originX,
  required double originY,
}) {
  final Map<String, MeshBuilder> builders = <String, MeshBuilder>{};
  void put(
    String texture,
    double x0,
    double y0,
    double x1,
    double y1,
    List<double> uv,
    int colour,
    int layer, {
    double top = 0,
    double bottom = 0,
  }) {
    double wide(double x) => (x + originX) * fontPixel;
    double tall(double y) => (originY - y) * fontPixel;
    (builders[texture] ??= MeshBuilder()).quad(
      <double>[
        wide(x0 + top), tall(y0), 0, wide(x1 + top), tall(y0), 0, //
        wide(x1 + bottom), tall(y1), 0, wide(x0 + bottom), tall(y1), 0,
      ],
      <double>[uv[0], uv[1], uv[2], uv[1], uv[2], uv[3], uv[0], uv[3]],
      colour: colour,
      layer: layer,
    );
  }

  final ({String texture, double u, double v}) white = font.plate;
  final List<double> flat = <double>[white.u, white.v, white.u, white.v];
  if (plate >>> 24 != 0) {
    put(
      white.texture,
      plateRect[0],
      plateRect[1],
      plateRect[2],
      plateRect[3],
      flat,
      plate,
      0,
    );
  }
  final Seeded rolls = Seeded.of(scramble, layout.glyphs.length);
  int lastRow = -1;
  TextRun? lastRun;
  for (final PlacedGlyph placed in layout.glyphs) {
    final TextRun run = placed.run;
    final int colour = run.colour;
    final int dark = run.shadowColour ?? _quarter(run.colour);
    final Glyph glyph = run.obfuscated && placed.codepoint != 32
        ? font.scrambled(placed.glyph, rolls.nextBits())
        : placed.glyph;
    final double y = placed.row * TextLayout.rowHeight;
    if (!glyph.empty) {
      final double up = 7 - glyph.ascent, down = up + glyph.height;
      final double top = run.italic ? 1 - 0.25 * up : 0;
      final double bottom = run.italic ? 1 - 0.25 * down : 0;
      final double thick = run.bold ? 0.1 : 0;
      void letter(double by, int tint, int layer) {
        put(
          glyph.texture,
          placed.x + by - thick,
          y + up + (layer == 1 ? 1 : 0) - thick,
          placed.x + by + glyph.width + thick,
          y + down + (layer == 1 ? 1 : 0) + thick,
          glyph.uv,
          tint,
          layer,
          top: top,
          bottom: bottom,
        );
      }

      if (shadow && dark >>> 24 != 0) {
        letter(1, dark, 1);
        if (run.bold) letter(1 + glyph.boldBy, dark, 1);
      }
      final int tint = glyph.coloured ? colour | 0xFFFFFF : colour;
      letter(0, tint, 2);
      if (run.bold) letter(glyph.boldBy, tint, 3);
    }
    if (run.underlined || run.struck) {
      final bool first = placed.row != lastRow || !identical(run, lastRun);
      final double x0 = placed.x - (first ? 1 : 0);
      final double x1 = placed.x + placed.advance;
      void stroke(double from, double to) {
        if (shadow && dark >>> 24 != 0) {
          put(
            white.texture,
            x0 + 1,
            y + from + 1,
            x1 + 1,
            y + to + 1,
            flat,
            dark,
            1,
          );
        }
        put(white.texture, x0, y + from, x1, y + to, flat, colour, 4);
      }

      if (run.struck) stroke(3.5, 4.5);
      if (run.underlined) stroke(8, 9);
    }
    lastRow = placed.row;
    lastRun = run;
  }
  return <String, Mesh>{
    for (final MapEntry<String, MeshBuilder> entry in builders.entries)
      entry.key: entry.value.build(),
  };
}

int _quarter(int colour) =>
    colour & 0xFF000000 |
    ((colour >> 16) & 0xFF) ~/ 4 << 16 |
    ((colour >> 8) & 0xFF) ~/ 4 << 8 |
    (colour & 0xFF) ~/ 4;
