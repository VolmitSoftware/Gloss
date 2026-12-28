import 'dart:math' as math;

import '../../stage/hud/hud_font.dart';
import '../../stage/hud/hud_mark.dart';
import '../../stage/hud/hud_state.dart';
import '../../stage/hud/hud_text.dart';

/// A picture of the font with the lines by which the client sets it.
final class GlyphCell {
  const GlyphCell(
    this.id,
    this.name,
    this.line, {
    required this.height,
    required this.ascent,
    this.open = false,
  });

  final Object id;
  final String name;

  /// Its letters, one for each frame.
  final HudLine line;

  /// In pixels of the game. [ascent] is what stands over the base line.
  final int height, ascent;

  /// Whether Properties shows it.
  final bool open;

  int get _over => math.max(ascent, HudFont.line - 2);
  int get _under => math.max(height - ascent, 2);
}

/// The letters of the resource pack, large, each on its base line: the green
/// line is its ascent, the red one is where the next letter begins.
final class GlyphTable implements HudPart {
  const GlyphTable(this.cells, {this.scroll = 0, this.lines = true});

  final List<GlyphCell> cells;

  /// How far it was scrolled down.
  final double scroll;

  /// The lines are those of the pack.
  final bool lines;

  static const int zoom = 3, _top = 6, _gap = 6, _pad = 4;
  static const int _base = 0xFF8FB8FF, _ascent = 0xFF6BE39A, _next = 0xFFFF7A7A;

  static int _roomOn(HudSheet sheet) => sheet.height * 9 ~/ 20;

  /// How far it can be scrolled on [sheet].
  double scrollsOn(HudSheet sheet) =>
      math.max(0, _place(sheet).height - _roomOn(sheet)).toDouble();

  /// Rows that are as wide as the screen, each as high as its highest cell.
  ({
    List<({GlyphCell cell, int x, int y, int width, int over, int height})>
    places,
    int height,
  })
  _place(HudSheet sheet) {
    final List<
      ({GlyphCell cell, int x, int y, int width, int over, int height})
    >
    places =
        <({GlyphCell cell, int x, int y, int width, int over, int height})>[];
    int y = 0, x = _gap;
    List<(GlyphCell, int, int)> row = <(GlyphCell, int, int)>[];
    void close() {
      if (row.isEmpty) return;
      int over = 0, under = 0;
      for (final (GlyphCell cell, _, _) in row) {
        over = math.max(over, cell._over);
        under = math.max(under, cell._under);
      }
      final int height = (over + under) * zoom + 2 * _pad + 10;
      for (final (GlyphCell cell, int left, int width) in row) {
        places.add((
          cell: cell,
          x: left,
          y: y,
          width: width,
          over: over * zoom,
          height: height,
        ));
      }
      y += height + _gap;
      x = _gap;
      row = <(GlyphCell, int, int)>[];
    }

    for (final GlyphCell cell in cells) {
      final int width =
          math.max(
            sheet.font.width(cell.line) * zoom,
            math.min(sheet.font.widthOf(cell.name), 120),
          ) +
          2 * _pad;
      if (x > _gap && x + width + _gap > sheet.width) close();
      row.add((cell, x, width));
      x += width + _gap;
    }
    close();
    return (places: places, height: math.max(0, y - _gap));
  }

  @override
  void lay(HudSheet sheet) {
    final int room = _roomOn(sheet);
    final int from = scroll.clamp(0, scrollsOn(sheet)).round();
    sheet.crop(0, _top, sheet.width, room, () {
      for (final (
            :GlyphCell cell,
            :int x,
            :int y,
            :int width,
            :int over,
            :int height,
          )
          in _place(sheet).places) {
        final int top = _top + y - from;
        if (top + height <= _top || top >= _top + room) continue;
        _cell(sheet, cell, x, top, width, over, height);
        if (top >= _top && top + height <= _top + room) {
          sheet.spot(
            cell.id,
            x,
            top,
            width,
            height,
            label: cell.name,
            pressed: cell.open ? true : null,
          );
        }
      }
    });
  }

  void _cell(
    HudSheet sheet,
    GlyphCell cell,
    int x,
    int top,
    int width,
    int over,
    int height,
  ) {
    final bool hovered = sheet.hovers(x, top, width, height);
    sheet.fill(x, top, width, height, hovered ? 0xB0000000 : 0x90000000);
    if (cell.open) _frame(sheet, x, top, width, height);
    final int left = x + _pad, base = top + _pad + over;
    final int bottom = top + height - 11;
    if (lines) {
      sheet
        ..fill(x + 1, base, width - 2, 1, _base)
        ..fill(x + 1, base - cell.ascent * zoom, width - 2, 1, _ascent);
      double advance = 0;
      for (final HudRun run in cell.line.runs) {
        for (final int rune in run.text.runes) {
          advance += sheet.font.inRun(rune, run).advanceOf(run);
          sheet.fill(
            left + (advance * zoom).round(),
            top + 1,
            1,
            bottom - top - 1,
            _next,
          );
        }
      }
    }
    sheet
      // The base line is 7 under the top of a line.
      ..words(
        cell.line,
        left,
        base - 7 * zoom,
        scale: zoom.toDouble(),
        shadow: false,
      )
      ..crop(
        left,
        bottom,
        width - 2 * _pad + 1,
        10,
        () => sheet.words(HudLine.plain(cell.name), left, bottom),
      );
  }

  static void _frame(HudSheet sheet, int x, int y, int width, int height) =>
      sheet
        ..fill(x - 1, y - 1, width + 2, 1, 0xFFFFFFFF)
        ..fill(x - 1, y + height, width + 2, 1, 0xFFFFFFFF)
        ..fill(x - 1, y, 1, height, 0xFFFFFFFF)
        ..fill(x + width, y, 1, height, 0xFFFFFFFF);

  @override
  Iterable<String> get spoken => <String>[
    for (final GlyphCell cell in cells) cell.name,
  ];
}
