import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'hud_glyphs.dart';
import 'hud_text.dart';

/// A part of a letter that is one colour, in game pixels from the upper left
/// corner of its cell.
typedef HudInk = ({double x, double y, double width, double height});

final class HudGlyph {
  const HudGlyph(
    this.advance, {
    this.ink = const <HudInk>[],
    this.offset = 1,
    this.letter,
    this.cell,
  });

  /// From this letter to the next one.
  final double advance;
  final List<HudInk> ink;

  /// How far the shadow and the second stroke of bold text are set off.
  final double offset;

  /// Drawn with a font of the page, because the pack has no picture of it.
  final String? letter;

  /// A picture of the resource pack instead of [ink].
  final HudCell? cell;

  double advanceOf(HudRun run) => advance + (run.bold ? offset : 0);
}

/// Where the pixels of a letter are.
typedef _Cell = ({
  img.Image sheet,
  int left,
  int top,
  int width,
  int height,
  double scale,
  double down,
  double advance,
  double offset,
});

/// The letters of the client: its bitmap fonts, and Unifont for the symbols
/// they lack.
final class HudFont {
  HudFont._();

  factory HudFont.read(Uint8List list, Uint8List picture) {
    final Map<String, Object?> json =
        jsonDecode(utf8.decode(list)) as Map<String, Object?>;
    final img.Image sheet = img.decodePng(picture)!;
    final HudFont font = HudFont._();
    (json['spaces']! as Map<String, Object?>).forEach(
      (String letter, Object? advance) => font._glyphs[letter.runes.first] =
          HudGlyph((advance! as num).toDouble()),
    );
    final int across = sheet.width ~/ _side;
    int at = 1;
    for (final Object? entry in json['groups']! as List<Object?>) {
      final Map<String, Object?> group = entry! as Map<String, Object?>;
      final int tall = (group['cell']! as List<Object?>)[1]! as int;
      final double scale = (group['height']! as num) / tall;
      final List<int> widths = (group['widths']! as List<Object?>).cast<int>();
      int i = 0;
      for (final int rune in (group['chars']! as String).runes) {
        final int ink = widths[i++];
        font._cells[rune] = (
          sheet: sheet,
          left: at % across * _side,
          top: at ~/ across * _side,
          width: ink,
          height: tall,
          scale: scale,
          // The base line of a line is 7 under its top.
          down: 7.0 - (group['ascent']! as num),
          advance: (.5 + ink * scale).floorToDouble() + 1,
          offset: 1,
        );
        at++;
      }
    }
    return font;
  }

  static const int _side = 16;

  /// A line and the letters in it.
  static const int line = 9, letter = 8;

  final Map<int, _Cell> _cells = <int, _Cell>{};
  final Map<int, HudGlyph> _glyphs = <int, HudGlyph>{};
  final Map<double, List<int>> _alike = <double, List<int>>{};

  /// Called for a letter that neither font has, once until [addSymbols].
  void Function()? onMissing;
  bool _hasSymbols = false;

  /// What the resource pack of the server adds. Null without one.
  HudGlyphs? glyphs;

  void addSymbols(Uint8List list, Uint8List picture) {
    final img.Image sheet = img.decodePng(picture)!;
    int at = 0;
    for (final Object? entry
        in jsonDecode(utf8.decode(list)) as List<Object?>) {
      final List<Object?> run = entry! as List<Object?>;
      for (int i = 0; i < (run[1]! as int); i++) {
        final int rune = (run[0]! as int) + i;
        final int left = at % 64 * _side, top = at ~/ 64 * _side;
        at++;
        final HudGlyph? known = _glyphs[rune];
        if (_cells.containsKey(rune) || known != null && known.letter == null) {
          continue;
        }
        final (int from, int to) = _full(rune)
            ? (0, _side - 1)
            : _inked(sheet, left, top);
        _glyphs.remove(rune);
        _cells[rune] = (
          sheet: sheet,
          left: left + from,
          top: top,
          width: to - from + 1,
          height: _side,
          scale: .5,
          down: 0,
          advance: ((to - from + 1) ~/ 2 + 1).toDouble(),
          offset: .5,
        );
      }
    }
    _hasSymbols = true;
  }

  /// `size_overrides` of `unifont.json`: these keep their whole cell.
  static bool _full(int rune) =>
      rune >= 0x3001 && rune <= 0x30FF || rune >= 0xFF01 && rune <= 0xFF5E;

  static (int, int) _inked(img.Image sheet, int left, int top) {
    int from = _side, to = -1;
    for (int y = 0; y < _side; y++) {
      for (int x = 0; x < _side; x++) {
        if (sheet.getPixel(left + x, top + y).r == 0) continue;
        if (x < from) from = x;
        if (x > to) to = x;
      }
    }
    return to < 0 ? (0, _side - 1) : (from, to);
  }

  HudGlyph of(int rune) => _glyphs[rune] ??= switch (_cells[rune]) {
    final _Cell cell => HudGlyph(
      cell.advance,
      ink: _trace(cell),
      offset: cell.offset,
    ),
    null => _strange(rune),
  };

  /// The letter as [run] writes it, whose font can be one of the pack.
  HudGlyph inRun(int rune, HudRun run) => switch (run.font) {
    null => of(rune),
    final String font => glyphs?.of(font, rune) ?? _missing,
  };

  /// `SpecialGlyphs.MISSING`: a frame of 5 by 8.
  static const HudGlyph _missing = HudGlyph(
    6,
    ink: <HudInk>[
      (x: 0, y: 0, width: 5, height: 1),
      (x: 0, y: 1, width: 1, height: 6),
      (x: 4, y: 1, width: 1, height: 6),
      (x: 0, y: 7, width: 5, height: 1),
    ],
  );

  HudGlyph _strange(int rune) {
    if (rune >= 0xE000 && rune <= 0xF8FF) return _missing;
    if (!_hasSymbols) onMissing?.call();
    // Unifont has 8 or 16 columns for a letter, half a pixel each.
    final bool wide = rune >= 0x1100 && rune < 0xFB00 || rune >= 0x1F000;
    return HudGlyph(wide ? 9 : 5, letter: String.fromCharCode(rune));
  }

  /// The pixels of a letter as few rectangles: runs in a row, joined with the
  /// same run in the rows above.
  static List<HudInk> _trace(_Cell cell) {
    final List<HudInk> done = <HudInk>[];
    Map<(int, int), int> open = <(int, int), int>{};
    void close((int, int) run, int from, int to) => done.add((
      x: run.$1 * cell.scale,
      y: from * cell.scale + cell.down,
      width: (run.$2 - run.$1) * cell.scale,
      height: (to - from) * cell.scale,
    ));
    for (int y = 0; y <= cell.height; y++) {
      final Map<(int, int), int> next = <(int, int), int>{};
      int? start;
      for (int x = 0; x <= cell.width; x++) {
        final bool set = y < cell.height && x < cell.width && _set(cell, x, y);
        if (set) {
          start ??= x;
        } else if (start != null) {
          final (int, int) run = (start, x);
          next[run] = open.remove(run) ?? y;
          start = null;
        }
      }
      open.forEach(((int, int) run, int from) => close(run, from, y));
      open = next;
    }
    return done;
  }

  static bool _set(_Cell cell, int x, int y) {
    final img.Pixel pixel = cell.sheet.getPixel(cell.left + x, cell.top + y);
    return (pixel.length == 4 ? pixel.a : pixel.r) != 0;
  }

  /// Another letter that is as wide, for obfuscated text.
  HudGlyph scrambled(HudGlyph glyph, int roll) {
    if (_alike.isEmpty) {
      _cells.forEach((int rune, _Cell cell) {
        if (cell.offset == 1 && cell.width > 0) {
          (_alike[cell.advance] ??= <int>[]).add(rune);
        }
      });
    }
    final List<int>? others = _alike[glyph.advance];
    return others == null ? glyph : of(others[roll % others.length]);
  }

  double widthOfRun(HudRun run) {
    double width = 0;
    for (final int rune in run.text.runes) {
      width += inRun(rune, run).advanceOf(run);
    }
    return width;
  }

  /// In whole pixels, as the client measures.
  int width(HudLine line) {
    double width = 0;
    for (final HudRun run in line.runs) {
      width += widthOfRun(run);
    }
    return width.ceil();
  }

  int widthOf(String text) => width(HudLine.plain(text));

  /// `StringSplitter.splitLines`: a line breaks at its last space, or inside
  /// of a word that has none.
  List<HudLine> wrap(HudLine text, int width) => <HudLine>[
    for (final HudLine line in text.split) ..._wrap(line, width),
  ];

  List<HudLine> _wrap(HudLine line, int limit) {
    final List<({int rune, HudRun run})> letters = <({int rune, HudRun run})>[
      for (final HudRun run in line.runs)
        for (final int rune in run.text.runes) (rune: rune, run: run),
    ];
    final List<HudLine> lines = <HudLine>[];
    int start = 0;
    while (true) {
      double width = 0;
      int? space, end;
      for (int i = start; i < letters.length; i++) {
        if (letters[i].rune == 0x20) space = i;
        final HudRun run = letters[i].run;
        final double advance = inRun(letters[i].rune, run).advanceOf(run);
        width += advance;
        if (width > limit && i > start) {
          end = space ?? i;
          break;
        }
      }
      lines.add(_join(letters.sublist(start, end ?? letters.length)));
      if (end == null) return lines;
      start = letters[end].rune == 0x20 ? end + 1 : end;
      if (start >= letters.length) return lines;
    }
  }

  static HudLine _join(List<({int rune, HudRun run})> letters) {
    final List<HudRun> runs = <HudRun>[];
    final List<int> text = <int>[];
    for (int i = 0; i < letters.length; i++) {
      text.add(letters[i].rune);
      if (i + 1 == letters.length ||
          !identical(letters[i + 1].run, letters[i].run)) {
        runs.add(letters[i].run.withText(String.fromCharCodes(text)));
        text.clear();
      }
    }
    return HudLine(runs);
  }

  /// `ComponentRenderUtils.wrapComponents`: chat sets what a line had no room
  /// for in by a space.
  List<HudLine> wrapChat(HudLine text, int width) => <HudLine>[
    for (final HudLine written in text.split)
      for (final (int i, HudLine line) in _wrap(written, width).indexed)
        i == 0 ? line : _indent.followedBy(line),
  ];

  static const HudLine _indent = HudLine(<HudRun>[HudRun(' ')]);
}
