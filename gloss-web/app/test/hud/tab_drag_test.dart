/// The cells, sections and corners of the tab list go where the pointer brings
/// them.
library;

import 'package:gloss_editor/kinds/tablist/tab_drag.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/parts/tab_list.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

Map<String, Object?> _cell(int row, String text) => <String, Object?>{
  'column': 0,
  'row': row,
  'text': text,
};

/// Two columns of 20: two fixed cells, a section below them, one beside.
final Map<String, Object?> _list = <String, Object?>{
  'schemaVersion': 3,
  'revision': 1,
  'show': true,
  'headerFooter': <String, Object?>{
    'enabled': true,
    'show': true,
    'presentation': <String, Object?>{'header': 'Market', 'footer': 'Trade'},
  },
  'listNames': <String, Object?>{
    'enabled': true,
    'show': true,
    'presentation': <String, Object?>{'format': r'$player'},
  },
  'layout': <String, Object?>{
    'enabled': true,
    'show': true,
    'entries': 30,
    'slots': <Object?>[_cell(0, 'One'), _cell(1, 'Two')],
    'sections': <Object?>[
      <String, Object?>{
        'id': 'staff',
        'column': 0,
        'row': 3,
        'columns': 1,
        'rows': 4,
      },
      <String, Object?>{
        'id': 'all',
        'column': 1,
        'row': 0,
        'columns': 1,
        'rows': 5,
      },
    ],
  },
};

const PartRef _layout = PartRef('layout', LookSpec.defaultKey);
const PartRef _staff = PartRef('sections', 'staff', within: _layout);

void main() {
  test('a grid takes only what lies inside and apart', () {
    TabPlace at(int column, int row, [int columns = 1, int rows = 1]) =>
        (column: column, row: row, columns: columns, rows: rows);
    expect(tabFits(30, <TabPlace>[at(1, 14), at(0, 0, 1, 15)]), isTrue);
    expect(tabFits(30, <TabPlace>[at(1, 15)]), isFalse);
    expect(tabFits(30, <TabPlace>[at(2, 0)]), isFalse);
    // The last column is shorter.
    expect(tabFits(29, <TabPlace>[at(1, 14)]), isFalse);
    expect(tabFits(30, <TabPlace>[at(0, 0, 2, 2), at(1, 1)]), isFalse);
  });

  test('columns are as long as the client makes them', () {
    expect(tabEntries(1, 0), 1);
    expect(tabEntries(1, 7), 7);
    expect(tabEntries(2, 1), 22);
    expect(tabEntries(3, 1), 42);
    expect(tabEntries(4, 1), 64);
    expect(tabEntries(9, 99), 80);
    for (int columns = 1; columns <= 4; columns++) {
      for (int rows = 0; rows <= 21; rows++) {
        final int entries = tabEntries(columns, rows);
        expect(HudTab.columnsOf(entries), columns);
      }
    }
  });

  group('on the stage', () {
    late ScreenDriver screen;
    setUp(() async => screen = await openHud(WorkspaceDocKind.tablist, _list));

    HudTab tab() => screen.onScreen.tab!;

    /// The middle of a cell.
    (int, int) at(int column, int row) {
      final HudTabGrid grid = tab().gridOn(screen.sheet);
      return (grid.leftOf(column) + grid.cellWidth ~/ 2, grid.topOf(row) + 4);
    }

    (int, int) spot(String id, [int columns = 0, int rows = 0]) {
      final HudTabGrid grid = tab().gridOn(screen.sheet);
      final HudSpot spot = screen.sheet.spots.singleWhere(
        (HudSpot spot) => spot.id == id,
      );
      return (
        spot.x + (id == HudTab.corner ? 0 : 6) + columns * (grid.cellWidth + 5),
        spot.y + (id == HudTab.corner ? 0 : 6) + rows * 9,
      );
    }

    test('a fixed cell goes to a free one in one step', () async {
      await screen.dragOver(
        <(int, int)>[at(0, 0), at(0, 7), at(1, 9)],
        between: () async {
          expect(tab().cells[15 + 9].name.plain, 'One');
          expect(tab().open, (column: 1, row: 9, columns: 1, rows: 1));
          expect(screen.file('layout.slots[0].row'), 0);
        },
      );
      expect(screen.file('layout.slots[0].column'), 1);
      expect(screen.file('layout.slots[0].row'), 9);
      expect(screen.undoLabel, 'move cell');
      expect(
        screen.session.ui.part,
        const PartRef('cells', '0', within: _layout),
      );
      expect(screen.issues, isEmpty);
      await screen.undo();
      expect(screen.file('layout.slots[0].column'), 0);
      expect(screen.file('layout.slots[0].row'), 0);
      screen.expectNothingWrong();
    });

    test('two fixed cells change places', () async {
      await screen.dragOver(<(int, int)>[at(0, 0), at(0, 1)]);
      expect(screen.file('layout.slots[0].row'), 1);
      expect(screen.file('layout.slots[1].row'), 0);
      expect(tab().cells.first.name.plain, 'Two');
    });

    test('a section stays before what it would cover', () async {
      // It is held by its second cell.
      await screen.dragOver(<(int, int)>[at(0, 4), at(0, 5), at(1, 4)]);
      expect(screen.file('layout.sections[0].column'), 0);
      expect(screen.file('layout.sections[0].row'), 4);
      await screen.dragOver(<(int, int)>[at(0, 5), at(0, 30)]);
      expect(screen.file('layout.sections[0].row'), 11);
      expect(screen.issues, isEmpty);
    });

    test('a press without a way opens it', () async {
      await screen.dragOver(<(int, int)>[at(0, 4), at(0, 4)]);
      expect(screen.session.ui.part, _staff);
      expect(tab().open, (column: 0, row: 3, columns: 1, rows: 4));
    });

    test('the corner of the open section makes it larger', () async {
      expect(
        screen.sheet.spots.map((HudSpot spot) => spot.id),
        isNot(contains(HudTab.partCorner)),
      );
      await screen.openPart(_staff);
      await screen.dragOver(<(int, int)>[
        spot(HudTab.partCorner),
        spot(HudTab.partCorner, 0, 2),
      ]);
      expect(screen.file('layout.sections[0].rows'), 6);
      expect(screen.session.ui.part, _staff);
      // The other section is in the way, so it stays as wide.
      await screen.dragOver(<(int, int)>[
        spot(HudTab.partCorner),
        spot(HudTab.partCorner, 1),
      ]);
      expect(screen.file('layout.sections[0].columns'), 1);
    });

    test('the corner of the list goes by whole rows and columns', () async {
      expect(tab().grips, isFalse);
      await screen.openPart(_layout);
      expect(tab().grips, isTrue);
      await screen.dragOver(<(int, int)>[
        spot(HudTab.corner),
        spot(HudTab.corner, 0, 2),
      ]);
      expect(screen.file('layout.entries'), 34);
      expect(screen.undoLabel, 'change Entries');
      // The second section needs its column.
      await screen.dragOver(<(int, int)>[
        spot(HudTab.corner),
        spot(HudTab.corner, -1),
      ]);
      expect(screen.file('layout.entries'), 34);
    });

    test('Escape and a lost pointer leave everything', () async {
      await screen.dragOver(<(int, int)>[at(0, 0), at(0, 9)], lost: true);
      await screen.dragOver(
        <(int, int)>[at(0, 0), at(0, 9)],
        between: () async {
          await screen.focus('Two, Fixed cell 2');
          await screen.key('Escape');
        },
      );
      expect(screen.file('layout.slots[0].row'), 0);
      expect(tab().cells.first.name.plain, 'One');
    });
  });
}
