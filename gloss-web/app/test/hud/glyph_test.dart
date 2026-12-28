/// The letters of a glyph document: the table, and a text with them.
library;

import 'package:gloss_editor/kinds/glyph/glyph_table.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_state.dart';
import 'package:gloss_editor/stage/hud/hud_text.dart';
import 'package:gloss_editor/stage/hud/parts/hologram.dart';
import 'package:gloss_editor/stage/hud/parts/hotbar.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

const Map<String, Object?> _icons = <String, Object?>{
  'schemaVersion': 1,
  'revision': 1,
  'namespace': 'trails',
  'font': 'icons',
  'glyphs': <Object?>[
    <String, Object?>{'id': 'coin', 'image': 'coin.png', 'fallback': 'C'},
    <String, Object?>{
      'id': 'bar',
      'image': 'bar.png',
      'frames': 3,
      'fallback': '|',
    },
  ],
  'overlays': <Object?>[
    <String, Object?>{'id': 'frame', 'image': 'frame.png'},
  ],
  'space': <String, Object?>{
    'enabled': true,
    'range': <Object?>[-4, 4],
  },
  'waypointStyles': <Object?>[
    <String, Object?>{
      'id': 'quest',
      'sprites': <Object?>[
        <String, Object?>{'id': 'near', 'image': 'near.png'},
        <String, Object?>{'id': 'far', 'image': 'far.png'},
      ],
    },
  ],
};

Future<ScreenDriver> _open([Map<String, Object?> document = _icons]) =>
    openHud(WorkspaceDocKind.glyph, document);

HudLine _said(ScreenDriver screen) => screen.onScreen.chat!.lines.last.text;

GlyphTable _table(ScreenDriver screen) =>
    screen.onScreen.behind.whereType<GlyphTable>().single;

void main() {
  test('the chat and the world show the letters of the pack', () async {
    final ScreenDriver screen = await _open();
    final HudRun coin = _said(screen).runs.first;
    expect(coin.font, 'trails:icons');
    expect(coin.text.runes.single, 0xE000);
    final HudHologram world = screen.onScreen.behind
        .whereType<HudHologram>()
        .single;
    expect(world.lines.single, _said(screen));
    screen.expectNothingWrong();
  });

  test('the table has every picture with its lines', () async {
    final ScreenDriver screen = await _open();
    final GlyphTable table = _table(screen);
    expect(table.cells.map((GlyphCell cell) => cell.name), <String>[
      'coin',
      'bar',
      'frame',
    ]);
    expect(table.cells[1].line.plain.runes, <int>[
      0xE001,
      0xE002,
      0xE003,
    ], reason: 'each frame is a letter');
    expect(table.cells.first.ascent, 7);
    final HudSheet sheet = screen.sheet;
    final HudSpot spot = sheet.spots.firstWhere(
      (HudSpot spot) => spot.label == 'coin',
    );
    final int across = spot.x + 4 + 9 * GlyphTable.zoom;
    expect(
      sheet.marks.whereType<HudFill>().any(
        (HudFill fill) => fill.width == 1 && fill.x == across,
      ),
      isTrue,
      reason: 'the next letter begins there',
    );
  });

  test('a press on a letter puts it into the line', () async {
    final ScreenDriver screen = await _open();
    await screen.pressStage('coin');
    await screen.pressStage('bar');
    await screen.pressStage('frame');
    expect(
      screen.onScreen.chat!.typed!.text,
      "{{glyph('coin')}}{{meter('bar', 1, 2)}}{{overlay('frame')}}",
    );
    await screen.focus('Message');
    await screen.key('Enter');
    expect(_said(screen).plain.runes, <int>[
      0xE000,
      0xE003,
      0xE003,
      0xE001,
      0xE004,
    ]);
  });

  test('a player without the pack reads the fallback', () async {
    final ScreenDriver screen = await _open();
    await screen.press('Without pack');
    expect(_said(screen).plain, 'C |');
    expect(_table(screen).lines, isFalse);
    expect(_table(screen).cells.first.line.plain, 'C');
    await screen.press('Without pack');
    expect(_said(screen).runs.first.font, 'trails:icons');
  });

  test('a waypoint style shows on the locator bar', () async {
    final ScreenDriver screen = await _open();
    expect(
      screen.onScreen.hotbar!.dots!.map((HudDot dot) => dot.sprite),
      <String>['near', 'far'],
    );
    await screen.pressStage('quest near');
    expect(screen.session.ui.part, const PartRef('waypoint-styles', 'quest'));
  });

  test('an empty document says so', () async {
    final ScreenDriver screen = await _open(<String, Object?>{
      ..._icons,
      'glyphs': <Object?>[],
      'overlays': <Object?>[],
    });
    expect(screen.shows('No glyphs'), isTrue);
    expect(screen.onScreen.behind.whereType<HudPart>(), isNotEmpty);
    screen.expectNothingWrong();
  });
}
