import 'dart:math' as math;

/// A letter as the client's font measures it, in pixels of the font.
final class Glyph {
  const Glyph({
    required this.texture,
    required this.uv,
    required this.width,
    required this.height,
    required this.ascent,
    required this.advance,
    this.boldBy = 1,
    this.coloured = false,
  });

  /// Draws nothing and only moves on.
  const Glyph.space(double advance)
    : this(
        texture: '',
        uv: const <double>[0, 0, 0, 0],
        width: 0,
        height: 0,
        ascent: 0,
        advance: advance,
      );

  final String texture;

  /// Left, top, right and bottom, 0 to 1.
  final List<double> uv;

  final double width;
  final double height;

  /// From the base line up to the top edge.
  final double ascent;

  final double advance;

  /// How far the second stroke of bold text is set off.
  final double boldBy;

  /// A picture that keeps its own colours, such as a head or an item.
  final bool coloured;

  bool get empty => width == 0;

  double advanceOf(bool bold) => advance + (bold ? boldBy : 0);
}

/// Letters of the game font and of the packs of an editor.
///
/// Later calls of [add] win, as a resource pack does over the client.
final class GameFont {
  GameFont({this.fallback});

  factory GameFont.fromJson(
    Map<String, Object?> json, {
    String texture = 'font',
    Glyph? Function(int codepoint)? fallback,
  }) {
    final GameFont font = GameFont(fallback: fallback);
    final double width = (json['width']! as num).toDouble();
    final double height = (json['height']! as num).toDouble();
    final int across = width ~/ _cell;
    font.plate = (texture: texture, u: 8 / width, v: 8 / height);
    (json['spaces']! as Map<String, Object?>).forEach(
      (String char, Object? advance) =>
          font.add(char.runes.first, Glyph.space((advance! as num).toDouble())),
    );
    int index = 1;
    for (final Object? entry in json['groups']! as List<Object?>) {
      final Map<String, Object?> group = entry! as Map<String, Object?>;
      final List<Object?> cell = group['cell']! as List<Object?>;
      final double tall = (group['height']! as num).toDouble();
      final double scale = tall / (cell[1]! as num);
      final List<int> widths = (group['widths']! as List<Object?>).cast<int>();
      int i = 0;
      for (final int codepoint in (group['chars']! as String).runes) {
        final int ink = widths[i++];
        final double left = (index % across * _cell).toDouble();
        final double top = (index ~/ across * _cell).toDouble();
        final double inkWide = math.max(ink, 1).toDouble();
        font.add(
          codepoint,
          Glyph(
            texture: texture,
            uv: <double>[
              left / width,
              top / height,
              (left + inkWide) / width,
              (top + (cell[1]! as num)) / height,
            ],
            width: inkWide * scale,
            height: tall,
            ascent: (group['ascent']! as num).toDouble(),
            advance: (0.5 + ink * scale).floorToDouble() + 1,
          ),
        );
        index++;
      }
    }
    return font;
  }

  static const int _cell = 16;

  final Map<int, Glyph> _glyphs = <int, Glyph>{};
  final Map<int, List<Glyph>> _sameWidth = <int, List<Glyph>>{};

  /// Asked for a letter nobody added.
  Glyph? Function(int codepoint)? fallback;

  /// A white pixel for plates, underlines and strikes.
  ({String texture, double u, double v}) plate = (texture: 'font', u: 0, v: 0);

  static const Glyph _missing = Glyph.space(6);

  void add(int codepoint, Glyph glyph) {
    _glyphs[codepoint] = glyph;
    _sameWidth.clear();
  }

  bool knows(int codepoint) => _glyphs.containsKey(codepoint);

  Glyph of(int codepoint) =>
      _glyphs[codepoint] ?? fallback?.call(codepoint) ?? _missing;

  /// Obfuscated text takes any letter that is as wide.
  Glyph scrambled(Glyph glyph, int roll) {
    if (_sameWidth.isEmpty) {
      for (final Glyph other in _glyphs.values) {
        if (other.empty || other.coloured) continue;
        (_sameWidth[other.advance.ceil()] ??= <Glyph>[]).add(other);
      }
    }
    final List<Glyph>? others = _sameWidth[glyph.advance.ceil()];
    return others == null ? glyph : others[roll % others.length];
  }
}
