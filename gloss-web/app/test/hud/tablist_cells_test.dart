/// Vectors of the plugin and of the client: the default skins, the order of
/// the list, and what a cell without a player shows.
library;

import 'package:gloss_editor/logic/scoreboard_selection.dart';
import 'package:gloss_editor/logic/tablist_layout_preview.dart';
import 'package:gloss_editor/logic/tablist_skins.dart';
import 'package:gloss_editor/model/gloss_tab_layout.dart';
import 'package:test/test.dart';

GlossTabPreviewPlayer _player(String name, {int order = 0, bool npc = false}) =>
    GlossTabPreviewPlayer(
      name: name,
      order: order,
      npc: npc,
      cell: GlossTabPreviewCell(name, 42, face: playerSkinOf(name)),
      scope: GlossConditionContext(
        variables: <String, Object?>{'subject.name': name},
      ),
    );

void main() {
  test('a cell gets the skin that the client makes from its id', () {
    expect(
      <int, String>{
        for (final int cell in <int>[0, 1, 2, 3, 79]) cell: cellSkinOf(cell),
      },
      <int, String>{
        0: 'wide/noor',
        1: 'slim/kai',
        2: 'slim/makena',
        3: 'slim/alex',
        79: 'slim/steve',
      },
    );
    expect(playerSkinOf('Steve'), 'wide/efe');
    expect(playerSkinOf('Cyberpwn'), 'slim/noor');
  });

  test('a weight is rounded before players are sorted', () {
    expect(
      <int>[
        for (final double weight in <double>[
          1.4,
          1.5,
          -.5,
          -1.5,
          double.nan,
          1e12,
        ])
          glossTabListOrder(weight),
      ],
      <int>[1, 2, 0, -1, 0, 2147483647],
    );
  });

  test('empty and counting cells have all bars and no hat', () {
    final List<GlossTabPreviewCell> cells = glossTabLayoutCells(
      GlossTabLayout(
        enabled: true,
        entries: 5,
        slots: <GlossTabSlot>[GlossTabSlot(row: 4, text: 'Rules', ping: -1)],
        sections: <GlossTabSection>[
          GlossTabSection(id: 'one', rows: 2, overflow: 'count'),
          GlossTabSection(id: 'npc', row: 2, rows: 2, filter: 'false'),
        ],
      ),
      <GlossTabPreviewPlayer>[_player('A'), _player('B'), _player('C')],
    );
    expect(
      <(String, int, bool)>[
        for (final GlossTabPreviewCell cell in cells)
          (cell.text, cell.ping, cell.hat),
      ],
      <(String, int, bool)>[
        ('A', 42, true),
        ('+2', 0, false),
        ('', 0, false),
        ('', 0, false),
        ('Rules', -1, true),
      ],
    );
    expect(cells[0].face, playerSkinOf('A'));
    expect(cells[1].face, cellSkinOf(1));
  });

  test('somebody of another plugin comes only where he is asked for', () {
    List<String> names({required bool npcs}) => <String>[
      for (final GlossTabPreviewCell cell in glossTabLayoutCells(
        GlossTabLayout(
          enabled: true,
          entries: 2,
          sections: <GlossTabSection>[
            GlossTabSection(rows: 2, includeNpcs: npcs),
          ],
        ),
        <GlossTabPreviewPlayer>[_player('Shop', npc: true), _player('Z')],
      ))
        cell.text,
    ];
    expect(names(npcs: false), <String>['Z', '']);
    expect(names(npcs: true), <String>['Shop', 'Z']);
  });
}
