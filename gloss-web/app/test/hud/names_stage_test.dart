/// The names of a document where players read them.
library;

import 'package:gloss_editor/model/gloss_names.dart';
import 'package:gloss_editor/stage/hud/hud_state.dart';
import 'package:gloss_editor/stage/hud/parts/hologram.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

Future<ScreenDriver> _open(Map<GlossNameCategory, String> names) =>
    openHud(WorkspaceDocKind.names, <String, Object?>{
      'schemaVersion': 1,
      'revision': 1,
      for (final MapEntry<GlossNameCategory, String> name in names.entries)
        name.key.name: <String, Object?>{'some_key': name.value},
    });

List<String> _world(HudState screen) => <String>[
  for (final HudHologram text in screen.behind.whereType<HudHologram>())
    for (final line in text.lines) line.plain,
];

void main() {
  test('an item has its name over the drop and in chat', () async {
    final ScreenDriver screen = await _open(<GlossNameCategory, String>{
      GlossNameCategory.materials: '&bExcalibur',
    });
    expect(_world(screen.onScreen), <String>['16x Excalibur']);
    // The plugin sends it as letters there.
    expect(
      screen.onScreen.chat!.lines.single.text.plain,
      '<Builder> [&bExcalibur]',
    );
    expect(screen.page.outline, contains('some_key'));
    expect(screen.page.outline, contains('Some Key'));
    screen.expectNothingWrong();
  });

  test('every category has its place, one press after the other', () async {
    final ScreenDriver screen = await _open(<GlossNameCategory, String>{
      for (final GlossNameCategory category in GlossNameCategory.values)
        category: 'My ${category.name}',
    });
    await screen.pressStage('16x My materials');
    expect(_world(screen.onScreen).first, 'My entities');
    expect(screen.onScreen.chat, isNull);
    await screen.pressStage('My entities');
    expect(screen.onScreen.tab!.header!.plain, 'My worlds');
    await screen.pressStage('Tab list');
    expect(
      screen.onScreen.tab!.cells.first.name.plain,
      endsWith(' My gameModes'),
    );
    await screen.pressStage('Tab list');
    expect(screen.onScreen.tab!.header!.plain, 'My dimensions');
    await screen.pressStage('Tab list');
    expect(_world(screen.onScreen).single, '-4 My damageCauses');
    await screen.pressStage('-4 My damageCauses');
    expect(screen.onScreen.actionBar!.line.plain, 'My effects 1:30');
    await screen.pressStage('My effects 1:30');
    expect(
      screen.onScreen.chat!.lines.single.text.plain,
      startsWith('[My groups] '),
    );
    await screen.pressStage('Tab list');
    expect(_world(screen.onScreen).single, '16x My materials');
  });

  test('a document without names says so', () async {
    final ScreenDriver screen = await _open(<GlossNameCategory, String>{});
    expect(screen.page.outline, contains('No entries'));
  });
}
