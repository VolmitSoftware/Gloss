import 'dart:math' as math;

import '../../l10n/hui_localizations.dart';
import '../../model/gloss_tab_layout.dart';
import '../../property/json_path.dart';
import '../../stage/hud/draft.dart';
import '../../stage/hud/hud_view.dart';
import '../../stage/hud/parts/tab_list.dart';

/// Where the fixed cells of [layout] lie, then its sections.
List<TabPlace> tabPlaces(GlossTabPresentation layout) => <TabPlace>[
  for (final GlossTabSlot slot in layout.slots)
    (column: slot.column, row: slot.row, columns: 1, rows: 1),
  for (final GlossTabSection section in layout.sections)
    (
      column: section.column,
      row: section.row,
      columns: section.columns,
      rows: section.rows,
    ),
];

/// Whether the server takes a grid of [entries] with [places] in it.
bool tabFits(int entries, List<TabPlace> places) {
  final GlossTabPresentation grid = GlossTabPresentation(entries: entries);
  final Set<(int, int)> taken = <(int, int)>{};
  for (final TabPlace place in places) {
    for (int c = place.column; c < place.column + place.columns; c++) {
      for (int r = place.row; r < place.row + place.rows; r++) {
        if (c < 0 ||
            r < 0 ||
            r >= grid.rows ||
            c * grid.rows + r >= entries ||
            !taken.add((c, r))) {
          return false;
        }
      }
    }
  }
  return true;
}

/// The entries of a grid of whole columns, as near to [rows] as the client
/// lets one of [columns] be.
int tabEntries(int columns, int rows) {
  final int across = columns.clamp(1, 4);
  final int fewest = across == 1 ? 1 : 20 * (across - 1) ~/ across + 1;
  return across * rows.clamp(fewest, 20);
}

enum _Way { place, size, entries }

typedef _Hold = ({
  _Way way,
  int at,
  (int, int) cell,
  HudTabGrid grid,
  int middle,
  GlossTabPresentation layout,
  JsonPath holder,
});

/// What the pointer moves in the grid of the tab list until it lets go: a
/// fixed cell, a section, or a corner. It goes from cell to cell, and only
/// where the server takes it.
final class TabDrag extends Draft {
  _Hold? _hold;

  /// What Undo calls it.
  String get step => switch (_hold) {
    final _Hold hold when hold.way == _Way.size => 'change section',
    final _Hold hold when hold.way == _Way.place =>
      hold.at < hold.layout.slots.length ? 'move cell' : 'move section',
    _ => 'change ${huiText('Entries')}',
  };

  /// Which of [tabPlaces] it moves.
  int? get at => switch (_hold) {
    final _Hold hold when hold.way != _Way.entries => hold.at,
    _ => null,
  };

  /// Takes what lies under [press] in the grid [layout], which stands at
  /// [holder] in the document. [open] is the one that has a corner.
  bool take(
    HudPress press,
    HudTab tab,
    GlossTabPresentation layout,
    JsonPath holder, {
    int? open,
  }) {
    drop();
    final HudTabGrid grid = tab.gridOn(press.sheet);
    final (int, int) cell = grid.cellAt(press.x, press.y);
    final (_Way, int)? way = switch (press.id) {
      HudTab.corner => (_Way.entries, -1),
      HudTab.partCorner when open != null => (_Way.size, open),
      null => null,
      _ => switch (tabPlaces(layout).indexWhere(
        (TabPlace place) =>
            cell.$1 >= place.column &&
            cell.$1 < place.column + place.columns &&
            cell.$2 >= place.row &&
            cell.$2 < place.row + place.rows,
      )) {
        -1 => null,
        final int at => (_Way.place, at),
      },
    };
    if (way == null) return false;
    _hold = (
      way: way.$1,
      at: way.$2,
      cell: cell,
      grid: grid,
      middle: press.sheet.middle,
      layout: layout,
      holder: holder,
    );
    return true;
  }

  void move(HudPress press) {
    final _Hold? hold = _hold;
    if (hold == null) return;
    final Map<JsonPath, Object?>? next = switch (hold.way) {
      _Way.entries => _entries(hold, press),
      _Way.size => _placed(hold, _sized(hold, press)),
      _Way.place => _placed(hold, _moved(hold, press)),
    };
    if (next != null) values = next;
  }

  /// Lets go, and everything is as before. Answers whether it had moved.
  bool drop() {
    final bool moved = values.isNotEmpty;
    _hold = null;
    values = const <JsonPath, Object?>{};
    return moved;
  }

  static Map<JsonPath, Object?>? _entries(_Hold hold, HudPress press) {
    // The list stands in the middle, so both of its sides move.
    final int entries = tabEntries(
      ((2 * (press.x - hold.middle) + 5) / (hold.grid.cellWidth + 5)).round(),
      ((press.y - hold.grid.top) / HudTab.row).round(),
    );
    if (!tabFits(entries, tabPlaces(hold.layout))) return null;
    return <JsonPath, Object?>{
      if (entries != hold.layout.entries) hold.holder.key('entries'): entries,
    };
  }

  static TabPlace _sized(_Hold hold, HudPress press) {
    final TabPlace from = tabPlaces(hold.layout)[hold.at];
    int within(double size, int most) =>
        size.round().clamp(1, math.max(1, most));
    return (
      column: from.column,
      row: from.row,
      columns: within(
        (press.x - hold.grid.leftOf(from.column) + 5) /
            (hold.grid.cellWidth + 5),
        hold.layout.columns - from.column,
      ),
      rows: within(
        (press.y - hold.grid.topOf(from.row)) / HudTab.row,
        hold.layout.rows - from.row,
      ),
    );
  }

  static TabPlace _moved(_Hold hold, HudPress press) {
    final TabPlace from = tabPlaces(hold.layout)[hold.at];
    final (int column, int row) = hold.grid.cellAt(press.x, press.y);
    int within(int place, int most) => place.clamp(0, math.max(0, most));
    return (
      column: within(
        from.column + column - hold.cell.$1,
        hold.layout.columns - from.columns,
      ),
      row: within(from.row + row - hold.cell.$2, hold.layout.rows - from.rows),
      columns: from.columns,
      rows: from.rows,
    );
  }

  /// Two fixed cells change places. Null where the server refuses it.
  static Map<JsonPath, Object?>? _placed(_Hold hold, TabPlace to) {
    final List<TabPlace> before = tabPlaces(hold.layout);
    final List<TabPlace> after = <TabPlace>[...before];
    after[hold.at] = to;
    final int cells = hold.layout.slots.length;
    if (hold.at < cells) {
      final int other = before.indexOf(to);
      if (other >= 0 && other < cells) after[other] = before[hold.at];
    }
    if (!tabFits(hold.layout.entries, after)) return null;
    JsonPath placeOf(int at) => at < cells
        ? hold.holder.key('slots').at(at)
        : hold.holder.key('sections').at(at - cells);
    return <JsonPath, Object?>{
      for (int at = 0; at < after.length; at++)
        for (final (String name, int from, int to) in <(String, int, int)>[
          ('column', before[at].column, after[at].column),
          ('row', before[at].row, after[at].row),
          ('columns', before[at].columns, after[at].columns),
          ('rows', before[at].rows, after[at].rows),
        ])
          if (from != to) placeOf(at).key(name): to,
    };
  }
}
