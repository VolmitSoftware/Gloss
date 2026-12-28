import 'dart:math' as math;

import '../../../l10n/hui_localizations.dart';
import '../../slots.dart' show StageCursor;
import '../hud_mark.dart';
import '../hud_state.dart';
import '../hud_text.dart';

final class HudTabCell {
  const HudTabCell(
    this.name, {
    required this.face,
    this.hat = true,
    this.ping = 0,
    this.score,
    this.points,
    this.spectates = false,
    this.id,
    this.label,
    this.pressed,
  });

  final HudLine name;

  /// A skin of the client, such as `slim/alex`.
  final String face;
  final bool hat;

  /// In milliseconds. Below 0 there is no connection.
  final int ping;

  /// The text of an objective, or its [points] in half hearts.
  final HudLine? score;
  final int? points;
  final bool spectates;

  /// Answers a press on the cell. [label] names it when its [name] does not,
  /// and [pressed] is whether its part is open.
  final Object? id;
  final String? label;
  final bool? pressed;
}

/// Cells of the grid that belong together.
typedef TabPlace = ({int column, int row, int columns, int rows});

/// `PlayerTabOverlay`, on a server that checks accounts: with faces.
final class HudTab implements HudPart {
  const HudTab(
    this.cells, {
    this.header,
    this.footer,
    this.id,
    this.open,
    this.sizes = false,
    this.resizes = false,
    this.grips = false,
  });

  final List<HudTabCell> cells;

  /// Texts with line breaks. The client wraps them.
  final HudLine? header, footer;

  /// Answers a press anywhere on it.
  final Object? id;

  /// What is open in Properties, and whether its corner can be dragged.
  final TabPlace? open;
  final bool sizes;

  /// Whether the corner of the list can be dragged, and whether that shows
  /// before the pointer is there.
  final bool resizes, grips;

  /// The corners as ids of spots.
  static const String corner = 'tab-corner', partCorner = 'tab-part-corner';

  static const int most = 80, row = 9;

  /// `PlayerTabOverlay.extractPingIcon`, and the same limits in the server
  /// list.
  static String bars(int ping) => switch (ping) {
    < 0 => 'unknown',
    < 150 => '5',
    < 300 => '4',
    < 600 => '3',
    < 1000 => '2',
    _ => '1',
  };

  static int columnsOf(int cells) {
    int columns = 1, rows = cells;
    while (rows > 20) {
      columns++;
      rows = (cells + columns - 1) ~/ columns;
    }
    return columns;
  }

  /// Where the cells are, for whoever draws over them.
  HudTabGrid gridOn(HudSheet sheet) {
    final List<HudTabCell> shown = cells.take(most).toList();
    int name = 0, score = 0;
    final int spacer = sheet.font.widthOf(' ');
    for (final HudTabCell cell in shown) {
      name = math.max(name, sheet.font.width(cell.name));
      if (cell.score case final HudLine text) {
        final int width = sheet.font.width(text);
        score = math.max(score, width > 0 ? spacer + width : 0);
      }
      if (cell.points != null) score = 90;
    }
    final int columns = columnsOf(shown.length);
    final int rows = (shown.length + columns - 1) ~/ columns;
    final int slot =
        math.min(columns * (9 + name + score + 13), sheet.width - 50) ~/
        columns;
    final int all = slot * columns + (columns - 1) * 5;
    final List<HudLine> head = header == null
        ? const <HudLine>[]
        : sheet.font.wrap(header!, sheet.width - 50);
    return HudTabGrid._(
      left: sheet.middle - all ~/ 2,
      top: 10 + (header == null ? 0 : head.length * row + 1),
      columns: columns,
      rows: rows,
      cellWidth: slot,
      nameWidth: name,
      scoreWidth: score,
      header: head,
    );
  }

  @override
  void lay(HudSheet sheet) {
    final HudTabGrid grid = gridOn(sheet);
    final List<HudLine> foot = footer == null
        ? const <HudLine>[]
        : sheet.font.wrap(footer!, sheet.width - 50);
    int widest = grid.width;
    for (final HudLine line in <HudLine>[...grid.header, ...foot]) {
      widest = math.max(widest, sheet.font.width(line));
    }
    void plate(int top, int bottom) => sheet.fill(
      sheet.middle - widest ~/ 2 - 1,
      top - 1,
      widest ~/ 2 * 2 + 2,
      bottom - top + 1,
      0x80000000,
    );
    void lines(List<HudLine> lines, int top) {
      plate(top, top + lines.length * row);
      for (final (int i, HudLine line) in lines.indexed) {
        sheet.centered(line, sheet.middle, top + i * row);
      }
    }

    if (id case final Object id) {
      final int top = header == null ? grid.top : 10;
      final int bottom =
          grid.top +
          grid.rows * row +
          (footer == null ? 0 : foot.length * row + 1);
      sheet.spot(
        id,
        sheet.middle - widest ~/ 2 - 1,
        top - 1,
        widest ~/ 2 * 2 + 2,
        bottom - top + 1,
        label: huiText('Tab list'),
      );
    }
    if (header != null) lines(grid.header, 10);
    plate(grid.top, grid.top + grid.rows * row);
    for (final (int i, HudTabCell cell) in cells.take(most).indexed) {
      _cell(sheet, grid, cell, i);
    }
    if (footer != null) lines(foot, grid.top + grid.rows * row + 1);
    if (resizes) {
      final int x = grid.left + grid.width, y = grid.topOf(grid.rows);
      _corner(sheet, corner, x, y, x + 1, y, shows: grips);
    }
    if (open case final TabPlace open) _frame(sheet, grid, open);
  }

  void _frame(HudSheet sheet, HudTabGrid grid, TabPlace place) {
    final int left = grid.leftOf(place.column) - 1;
    final int top = grid.topOf(place.row) - 1;
    final int right =
        grid.leftOf(place.column + place.columns - 1) + grid.cellWidth;
    final int bottom = grid.topOf(place.row + place.rows - 1) + 8;
    const int color = 0xFFFFFFFF;
    sheet
      ..fill(left, top, right - left + 1, 1, color)
      ..fill(left, bottom, right - left + 1, 1, color)
      ..fill(left, top + 1, 1, bottom - top - 1, color)
      ..fill(right, top + 1, 1, bottom - top - 1, color);
    if (sizes) {
      _corner(sheet, partCorner, right, bottom, right - 6, bottom - 6);
    }
  }

  /// A grip with its middle at [x], [y], and the spot that takes it.
  static void _corner(
    HudSheet sheet,
    String id,
    int x,
    int y,
    int left,
    int top, {
    bool shows = true,
  }) {
    const int side = 12;
    sheet.spot(id, left, top, side, side, cursor: StageCursor.resizeDown);
    if (!shows && !sheet.hovers(left, top, side, side)) return;
    sheet
      ..fill(x - 2, y - 2, 5, 5, 0xFF000000)
      ..fill(x - 1, y - 1, 3, 3, 0xFFFFFFFF);
  }

  static void _cell(HudSheet sheet, HudTabGrid grid, HudTabCell cell, int i) {
    final int x = grid.leftOf(i ~/ grid.rows), y = grid.topOf(i % grid.rows);
    sheet
      ..fill(x, y, grid.cellWidth, 8, 0x20FFFFFF)
      ..image('face/${cell.face}', x, y);
    if (cell.hat) sheet.image('hat/${cell.face}', x, y);
    final int text = x + 9;
    sheet.words(cell.name, text, y, alpha: cell.spectates ? 0x90 / 255 : 1);
    if (!cell.spectates && grid.scoreWidth > 5) {
      final int left = text + grid.nameWidth + 1;
      final int right = left + grid.scoreWidth;
      if (cell.points case final int points) {
        _hearts(sheet, points, left, right, y);
      } else if (cell.score case final HudLine score) {
        sheet.words(score, right - sheet.font.width(score), y);
      }
    }
    sheet.image('icon/ping_${bars(cell.ping)}', x + grid.cellWidth - 11, y);
    if (cell.id case final Object id) {
      sheet.spot(
        id,
        x,
        y,
        grid.cellWidth,
        8,
        label: cell.label ?? cell.name.plain,
        pressed: cell.pressed,
      );
    }
  }

  static void _hearts(HudSheet sheet, int points, int left, int right, int y) {
    final int full = (points + 1) ~/ 2;
    if (full <= 0) return;
    final int all = math.max(points, 20) ~/ 2;
    final int each = math.min((right - left - 4) / all, 9).floor();
    if (each <= 3) {
      final double part = (points / 20).clamp(0, 1);
      final HudLine text = HudLine.plain(
        '${points / 2} hp',
        color:
            ((1 - part) * 255).truncate() << 16 | (part * 255).truncate() << 8,
      );
      sheet.words(text, (right + left - sheet.font.width(text)) ~/ 2, y);
      return;
    }
    for (int i = 0; i < all; i++) {
      final int x = left + i * each;
      sheet.image('hud/heart/container', x, y);
      if (i * 2 + 1 < points) sheet.image('hud/heart/full', x, y);
      if (i * 2 + 1 == points) sheet.image('hud/heart/half', x, y);
    }
  }

  @override
  Iterable<String> get spoken => <String>[
    if (header case final HudLine header)
      for (final HudLine line in header.split) line.plain,
    for (final HudTabCell cell in cells) ...<String>[
      cell.name.plain,
      ?cell.score?.plain,
    ],
    if (footer case final HudLine footer)
      for (final HudLine line in footer.split) line.plain,
  ];
}

final class HudTabGrid {
  const HudTabGrid._({
    required this.left,
    required this.top,
    required this.columns,
    required this.rows,
    required this.cellWidth,
    required this.nameWidth,
    required this.scoreWidth,
    required this.header,
  });

  final int left, top, columns, rows, cellWidth, nameWidth, scoreWidth;
  final List<HudLine> header;

  int get width => cellWidth * columns + (columns - 1) * 5;
  int leftOf(int column) => left + column * (cellWidth + 5);
  int topOf(int row) => top + row * HudTab.row;

  /// The column and the row of a point, also beside the grid.
  (int, int) cellAt(double x, double y) => (
    ((x - left) / (cellWidth + 5)).floor(),
    ((y - top) / HudTab.row).floor(),
  );
}
