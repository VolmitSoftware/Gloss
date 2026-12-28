/// The list behind the Tab key: its header, the names in it and its grid each
/// have a look of their own.
library;

import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:gloss_editor/stage/hud/parts/tab_list.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

Map<String, Object?> _look(
  String id,
  String when,
  Map<String, Object?> presentation,
) => <String, Object?>{
  'id': id,
  'priority': 10,
  'when': when,
  'presentation': presentation,
};

Map<String, Object?> _document({
  List<Object?> headers = const <Object?>[],
  List<Object?> names = const <Object?>[],
  Map<String, Object?>? layout,
}) => <String, Object?>{
  'schemaVersion': 3,
  'revision': 1,
  'show': true,
  'headerFooter': <String, Object?>{
    'enabled': true,
    'show': true,
    'presentation': <String, Object?>{
      'header': 'Market\nopen',
      'footer': 'Trade',
    },
    'variants': headers,
  },
  'listNames': <String, Object?>{
    'enabled': true,
    'show': true,
    'presentation': <String, Object?>{'format': r'$player'},
    'variants': names,
  },
  'layout': ?layout,
};

Map<String, Object?> _grid({
  int entries = 6,
  List<Object?> slots = const <Object?>[],
  List<Object?> sections = const <Object?>[],
  Map<String, Object?> skins = const <String, Object?>{},
}) => <String, Object?>{
  'entries': entries,
  'slots': slots,
  'sections': sections,
  'skins': skins,
};

Map<String, Object?> _cell(int column, int row, String text, {String? skin}) =>
    <String, Object?>{
      'column': column,
      'row': row,
      'text': text,
      'skin': ?skin,
    };

Map<String, Object?> _section(
  String id, {
  int row = 0,
  int rows = 1,
  String? filter,
  Map<String, Object?> more = const <String, Object?>{},
}) => <String, Object?>{
  'id': id,
  'column': 0,
  'row': row,
  'columns': 1,
  'rows': rows,
  'filter': ?filter,
  ...more,
};

Map<String, Object?> _layoutBlock(
  Map<String, Object?> grid, [
  List<Object?> looks = const <Object?>[],
]) => <String, Object?>{
  'enabled': true,
  'show': true,
  ...grid,
  'variants': looks,
};

Future<ScreenDriver> _open(
  Map<String, Object?> document, {
  double width = 1440,
  EditorMode mode = EditorMode.advanced,
}) => openHud(WorkspaceDocKind.tablist, document, width: width, mode: mode);

const PartRef _headers = PartRef('headerFooter', LookSpec.defaultKey);
const PartRef _names = PartRef('listNames', LookSpec.defaultKey);
const PartRef _layout = PartRef('layout', LookSpec.defaultKey);
const PartRef _nether = PartRef('layout', 'nether');

extension on ScreenDriver {
  HudTab get list => onScreen.tab!;

  static List<String> _plain(HudLine? text) => <String>[
    if (text != null)
      for (final HudLine line in text.split) line.plain,
  ];

  List<String> get header => _plain(list.header);
  List<String> get footer => _plain(list.footer);

  /// The cells in their order, column by column.
  List<String> get cells => <String>[
    for (final HudTabCell cell in list.cells) cell.name.plain,
  ];
}

void main() {
  for (final double width in <double>[1440, 390]) {
    test('the list stands over the game at $width', () async {
      final ScreenDriver screen = await _open(
        _document(
          names: <Object?>[
            _look('vip', "inGroup('subject', 'vip')", <String, Object?>{
              'format': r'[$group] $player',
            }),
          ],
        ),
        width: width,
      );
      await screen.showDesign();
      expect(screen.header, <String>['Market', 'open']);
      expect(screen.footer, <String>['Trade']);
      expect(screen.cells, hasLength(31));
      expect(screen.cells, containsAll(<String>['Cyberpwn', '[vip] Puretie']));
      // The client makes a second column for more than 20 players.
      expect(screen.list.gridOn(screen.sheet).rows, 16);
      // It sorts them itself.
      expect(screen.cells.first, 'AgentCooper');
      screen.expectNothingWrong();
    });
  }

  test('each of the three is switched off alone', () async {
    final ScreenDriver screen = await _open(
      _document(
        layout: _layoutBlock(
          _grid(sections: <Object?>[_section('all', rows: 6)]),
        ),
      ),
    );
    expect(screen.cells, hasLength(6));

    await screen.press('Enabled (Layout)');
    expect(screen.file('layout.enabled'), isFalse);
    expect(screen.file('layout.sections[0].id'), 'all');
    expect(screen.cells, hasLength(31));

    await screen.press('Enabled (Header and footer)');
    expect(screen.file('headerFooter.enabled'), isFalse);
    expect(screen.file('headerFooter.presentation.footer'), 'Trade');
    expect(screen.header, isEmpty);
    expect(screen.cells, hasLength(31));
  });

  test('a look of the header follows the sample, an open one wins', () async {
    final ScreenDriver screen = await _open(
      _document(
        headers: <Object?>[
          _look('nether', "viewer.world == 'world_nether'", <String, Object?>{
            'header': 'Hot',
            'footer': 'Lava',
          }),
        ],
      ),
    );
    expect(screen.header, <String>['Market', 'open']);
    await screen.openPart(const PartRef('headerFooter', 'nether'));
    expect(screen.header, <String>['Hot']);
    screen.expectText('Header and footer: nether');

    await screen.edit('Header', 'Hotter');
    expect(screen.header, <String>['Hotter']);
    expect(screen.file('headerFooter.presentation.header'), 'Market\nopen');
    await screen.openPart(_headers);
    expect(screen.header, <String>['Market', 'open']);
  });

  test('a new look takes the values of Default', () async {
    final ScreenDriver screen = await _open(_document());
    await screen.add('listNames');
    final String id = screen.parts('listNames').last.ref.key;
    expect(screen.file('listNames.variants[0].id'), id);
    expect(
      screen.file('listNames.variants[0].when'),
      "inGroup('subject', 'vip')",
    );
    await screen.edit('Format', r'* $player');
    expect(screen.cells.first, '* AgentCooper');
    // The token menu writes at the end of what is there.
    await screen.openPart(_names);
    expect(screen.file('listNames.presentation.format'), r'$player');
    expect(screen.cells.first, 'AgentCooper');
  });

  group('the grid', () {
    test('stands without a condition of its own, as on the server', () async {
      final ScreenDriver screen = await _open(
        _document(
          layout: _layoutBlock(
            _grid(entries: 20, slots: <Object?>[_cell(0, 0, 'Season 4')]),
          )..remove('show'),
        ),
      );
      await screen.showDesign();
      expect(screen.cells, hasLength(20));
      expect(screen.cells.first, 'Season 4');
    });

    test('a new section takes what is left of a column', () async {
      final ScreenDriver screen = await _open(
        _document(
          layout: _layoutBlock(
            _grid(entries: 20, sections: <Object?>[_section('top', rows: 12)]),
          ),
        ),
      );
      await screen.openPart(_layout);
      await screen.add('sections', within: _layout);
      expect(screen.file('layout.sections[1].row'), 12);
      expect(screen.file('layout.sections[1].rows'), 8);
      expect(screen.issues, isEmpty);
    });

    test('says once that a section lies over another', () async {
      final ScreenDriver screen = await _open(
        _document(
          layout: _layoutBlock(
            _grid(
              entries: 20,
              sections: <Object?>[
                _section('top', rows: 12),
                _section('all', rows: 20),
              ],
            ),
          ),
        ),
      );
      expect(screen.issues, <String>[
        'Fixed slots and roster sections cannot overlap.',
      ]);
    });

    test('takes cells, sections and skins', () async {
      final ScreenDriver screen = await _open(_document());
      await screen.openPart(_layout);
      await screen.edit('Entries', '40');
      expect(screen.file('layout.entries'), 40);
      screen.expectText('2 columns × 20 rows; Java 1.21.2 or later.');

      await screen.add('cells', within: _layout);
      expect(screen.file('layout.slots[0].column'), 0);
      expect(screen.file('layout.slots[0].row'), 0);
      await screen.edit('Text', '&6Welcome');
      await screen.openPart(_layout);
      await screen.add('cells', within: _layout);
      expect(screen.file('layout.slots[1].row'), 1);

      await screen.openPart(_layout);
      await screen.add('sections', within: _layout);
      // The first column is not free any more.
      expect(screen.file('layout.sections[0].column'), 1);
      expect(screen.file('layout.sections[0].rows'), 20);
      expect(
        <String>[
          for (final OpenPart part in screen.parts('cells', within: _layout))
            part.line.name,
        ],
        <String>['Welcome', 'Fixed cell 2'],
      );

      await screen.openPart(_layout);
      await screen.add('skins', within: _layout);
      expect(screen.file('layout.skins.skin.value'), '');
      await screen.edit('Value', 'texture');
      await screen.edit('Signature', 'signed');
      expect(screen.file('layout.skins.skin.signature'), 'signed');
      await screen.edit('Signature', '');
      expect(screen.file('layout.skins.skin'), <String, Object?>{
        'value': 'texture',
      });
      await screen.press('Undo reset Signature');
      expect(screen.file('layout.skins.skin.signature'), 'signed');
      screen.expectNothingWrong();
    });

    test('a skin keeps its wearers when it gets another name', () async {
      final ScreenDriver screen = await _open(
        _document(
          layout: _layoutBlock(
            _grid(
              slots: <Object?>[_cell(0, 0, 'A', skin: 'brand')],
              sections: <Object?>[
                _section(
                  'all',
                  row: 1,
                  rows: 2,
                  more: <String, Object?>{'skin': 'brand'},
                ),
              ],
              skins: <String, Object?>{
                'brand': <String, Object?>{'value': 'x'},
                'other': <String, Object?>{'value': 'y'},
              },
            ),
          ),
        ),
      );
      const PartRef skin = PartRef('skins', 'brand', within: _layout);
      await screen.openPart(skin);
      await screen.edit('Name', 'own');
      expect(
        (screen.file('layout.skins')! as Map<String, Object?>).keys,
        <String>['own', 'other'],
      );
      expect(screen.file('layout.slots[0].skin'), 'own');
      expect(screen.file('layout.sections[0].skin'), 'own');

      await screen.edit('Name', 'two words');
      expect(
        (screen.file('layout.skins')! as Map<String, Object?>).keys,
        <String>['own', 'other'],
      );
      screen.expectText(
        'Use a nonempty identifier containing letters, numbers, dots, '
        'hyphens or underscores.',
      );

      await screen.openPart(const PartRef('cells', '0', within: _layout));
      await screen.choose('Skin', 'other');
      expect(screen.file('layout.slots[0].skin'), 'other');
      await screen.choose('Skin', 'None');
      expect(
        (screen.file('layout.slots[0]')! as Map<String, Object?>)['skin'],
        anyOf(isNull, isEmpty),
      );
    });

    test('a look has its own grid and leaves Default alone', () async {
      final Map<String, Object?> grid = _grid(
        slots: <Object?>[_cell(0, 0, 'Overworld')],
        sections: <Object?>[_section('all', row: 1, rows: 3)],
      );
      final ScreenDriver screen = await _open(
        _document(
          layout: _layoutBlock(grid, <Object?>[
            _look(
              'nether',
              "viewer.world == 'world_nether'",
              _grid(
                entries: 2,
                slots: <Object?>[_cell(0, 0, 'Nether')],
                sections: <Object?>[_section('all', row: 1)],
              ),
            ),
          ]),
        ),
      );
      expect(screen.cells.first, 'Overworld');
      expect(screen.cells, hasLength(6));

      const PartRef cell = PartRef('cells', '0', within: _nether);
      await screen.openPart(cell);
      expect(screen.cells, hasLength(2));
      screen.expectText('Layout: nether');
      await screen.edit('Text', 'Lava');
      expect(screen.cells.first, 'Lava');
      expect(screen.file('layout.slots[0].text'), 'Overworld');

      await screen.openPart(_nether);
      await screen.add('skins', within: _nether);
      expect(
        screen.file('layout.variants[0].presentation.skins.skin.value'),
        '',
      );
      expect(screen.file('layout.skins'), anyOf(isNull, isEmpty));

      await screen.openPart(cell);
      await screen.press('What to do with Lava');
      await screen.press('Delete');
      expect(screen.file('layout.variants[0].presentation.slots'), isEmpty);
      expect(screen.file('layout.slots'), hasLength(1));
    });

    test('a section filters, sorts and counts the rest', () async {
      final ScreenDriver screen = await _open(
        _document(
          layout: _layoutBlock(
            _grid(
              entries: 5,
              sections: <Object?>[
                _section(
                  'staff',
                  filter:
                      "inGroup('subject', 'owner') || "
                      "inGroup('subject', 'moderator')",
                ),
                _section('members', row: 1, rows: 4),
              ],
            ),
          ),
        ),
      );
      // A player stands in every section that takes him.
      expect(screen.cells.first, 'Cyberpwn');
      expect(screen.cells.last, isNot(contains('more')));

      const PartRef members = PartRef('sections', 'members', within: _layout);
      await screen.openPart(members);
      await screen.pressGroup('Sort');
      await screen.press('Add sort key');
      await screen.press('Descending');
      expect(
        screen.file('layout.sections[1].sort[0]'),
        allOf(
          containsPair('expression', 'subject.name'),
          containsPair('direction', 'descending'),
        ),
      );
      expect(screen.cells[1], 'WindomEarle');

      await screen.pressGroup('Overflow');
      await screen.press('Count');
      expect(screen.cells.last, '+28');
      await screen.edit('Overflow text', '{count} more');
      expect(screen.cells.last, '28 more');
      await screen.press('Hide');
      expect(screen.cells.last, isNot('28 more'));
      expect(screen.file('layout.sections[1].overflowFormat'), '{count} more');
      screen.expectNothingWrong();
    });

    test('names of a section follow List names or its own format', () async {
      final ScreenDriver screen = await _open(
        _document(
          layout: _layoutBlock(
            _grid(entries: 2, sections: <Object?>[_section('all', rows: 2)]),
          ),
        ),
      );
      await screen.openPart(const PartRef('sections', 'all', within: _layout));
      await screen.edit('Format', r'> $player');
      expect(screen.cells.first, startsWith('> '));
      await screen.edit('Format', '');
      expect(screen.cells.first, isNot(startsWith('> ')));
      expect(screen.file('layout.sections[0]'), isNot(contains('format')));
    });
  });

  test('a cell opens where it stands', () async {
    final ScreenDriver screen = await _open(
      _document(
        layout: _layoutBlock(
          _grid(
            entries: 5,
            slots: <Object?>[_cell(0, 0, 'Welcome'), _cell(0, 1, 'Rules')],
            sections: <Object?>[_section('members', row: 2, rows: 3)],
          ),
        ),
      ),
    );
    await screen.press('Welcome, Fixed cell 1');
    expect(
      screen.session.ui.part,
      const PartRef('cells', '0', within: _layout),
    );
    screen.expectText('Layout: Default');
    await screen.press('AgentCooper, Section members');
    expect(
      screen.session.ui.part,
      const PartRef('sections', 'members', within: _layout),
    );
    screen.expectNothingWrong();
  });

  test('a hidden document says so', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      ..._document(),
      'show': false,
    });
    screen.expectText('The show condition is false for this sample.');
  });
}
