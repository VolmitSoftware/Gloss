import 'package:gloss_editor/kinds/waypoint/style_row.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';
import 'world_reading.dart';

void main() {
  test('styles come from the game, the glyphs and the keyboard', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: await fixtureHost(
        kinds: <WorkspaceDocKind>[
          WorkspaceDocKind.waypoint,
          WorkspaceDocKind.glyph,
        ],
      ),
    );
    await screen.focus('Style');
    await screen.type('Style', 'que');
    final String quest = '${_namespaceOf(screen)}:quest';
    expect(
      screen.page.option().all.map((option) => option.name),
      contains(contains(quest)),
    );
    await screen.key('ArrowDown');
    await screen.edit('Style', quest);
    expect(screen.value('style'), quest);

    await screen.edit('Style', 'Other:Star');
    expect(screen.value('style'), 'other:star');
    await screen.edit('Style', 'no key');
    expect(screen.value('style'), 'other:star');
    expect(
      screen.shows('Use default, bowtie, or a namespaced style key.'),
      isTrue,
    );
    await screen.edit('Style', 'bowtie');
    expect(screen.value('style'), 'bowtie');
    expect(
      screen.shows('Use default, bowtie, or a namespaced style key.'),
      isFalse,
    );
    screen.page.mustBeSound();
  });

  test('a style is a word of the game or a key', () {
    for (final String style in <String>['default', 'bowtie', 'gloss:a/b.c']) {
      expect(WaypointStyleRow.isStyle(style), isTrue, reason: style);
    }
    for (final String style in <String>[
      '',
      'star',
      'a:b:c',
      'gloss:/a',
      'gloss:a/',
      'gloss:a//b',
      'gloss:a..b',
      'gloss:A',
    ]) {
      expect(WaypointStyleRow.isStyle(style), isFalse, reason: style);
    }
  });

  test('range, fallback and audience', () async {
    final ScreenDriver screen = await openKind(WorkspaceDocKind.waypoint);
    await screen.edit('Range', '-4');
    expect(screen.value('range'), 0);
    await screen.edit('Range', '128');
    expect(screen.value('range'), 128);
    await screen.press('Bowtie');
    expect(screen.value('fallbackStyle'), 'bowtie');
    await screen.pressGroup('Audience');
    await screen.edit('Viewer condition', "inGroup('viewer', 'vip')");
    expect(screen.value('audience.when'), "inGroup('viewer', 'vip')");

    final ScreenDriver simple = await openKind(
      WorkspaceDocKind.waypoint,
      mode: EditorMode.simple,
    );
    expect(simple.shows('Fallback style'), isTrue);
    expect(simple.shows('Audience'), isFalse);
  });

  test('on a phone', () async {
    final ScreenDriver screen = await openKind(
      WorkspaceDocKind.waypoint,
      width: 390,
      touch: true,
    );
    await screen.press('Properties');
    await screen.edit('Color', '#00AAFF');
    expect(screen.value('color'), '#00AAFF');
    await screen.press('Entity');
    expect(screen.value('anchor'), <String, Object?>{'entity': ''});
    expect(screen.shows('Enter an entity UUID.'), isTrue);
    screen.page.mustBeSound();
  });
}

String _namespaceOf(ScreenDriver screen) =>
    RegExp(r'"namespace"\s*:\s*"([^"]+)')
        .firstMatch(
          screen.session.open!.workspace.docs
              .firstWhere(
                (WorkspaceDoc one) => one.kind == WorkspaceDocKind.glyph,
              )
              .json,
        )!
        .group(1)!;
