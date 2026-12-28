/// One glyph for the chat: found in the catalog or typed, with a second
/// spelling, and drawn as the chat shows it.
library;

import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_screen.dart';

import 'package:gloss_editor/state/editor_store.dart' show StoreNames;

Map<String, Object?> _emoji([
  Map<String, Object?> more = const <String, Object?>{},
]) => <String, Object?>{
  'schemaVersion': 1,
  'revision': 1,
  'trigger': '<3',
  'emoji': 'U+2764;',
  'enabled': true,
  ...more,
};

Future<ScreenDriver> _open(
  Map<String, Object?> document, {
  double width = 1440,
  EditorMode mode = EditorMode.simple,
}) => openHud(WorkspaceDocKind.emoji, document, width: width, mode: mode);

void main() {
  for (final double width in <double>[1440, 390]) {
    test('the glyph in the chat, the list and the world, at $width', () async {
      final ScreenDriver screen = await _open(_emoji(), width: width);
      await screen.showDesign();
      expect(screen.chat, '<Builder> SwiftSwamp smells >.< \u2764 \u2764');
      expect(screen.onScreen.tab!.spoken, contains('Builder \u2764'));
      expect(screen.onScreen.behind.single.spoken, <String>[
        '\u2764 Gloss',
        '\u2764',
      ]);
      await screen.say('I <3 :unknown:');
      expect(screen.chat, endsWith('\n<Builder> I \u2764 :unknown:'));
      screen.expectNothingWrong();
    });
  }

  test('a glyph is typed, or found by its name', () async {
    final ScreenDriver screen = await _open(_emoji());
    await screen.edit('Glyph', '\u2600');
    expect(screen.file('emoji'), '\u2600');
    expect(screen.chat, endsWith('\u2600 \u2600'));

    await screen.focus('Glyph');
    await screen.type('Glyph', 'down');
    // The names are read while the page is up already.
    await screen.until(() => screen.shows('\u2193'));
    await screen.key('Enter');
    expect(screen.file('emoji'), 'U+2193;');
    expect(screen.chat, endsWith('\u2193 \u2193'));
  });

  test('without a trigger only the name counts', () async {
    final ScreenDriver screen = await _open(_emoji());
    await screen.edit('Trigger', '');
    expect(screen.chat, endsWith('>.< \u2764'));
    await screen.edit('Trigger', ':)');
    expect(screen.chat, endsWith('\u2764 \u2764'));
  });

  test('one that is off or hidden leaves the message alone', () async {
    final ScreenDriver screen = await _open(
      _emoji(<String, Object?>{'trigger': '(y)'}),
    );
    final String token = ':${screen.store.menuId}:';
    await screen.press('Enabled');
    expect(screen.file('enabled'), isFalse);
    expect(screen.chat, endsWith('$token (y)'));
    screen.expectText(
      'Disabled: neither $token nor the trigger substitutes in game.',
    );
    await screen.press('Enabled');
    screen.page.run(
      () => screen.session.open!.document.write(
        const JsonPath('show'),
        'false',
        step: 'change show',
      ),
    );
    await screen.settle();
    expect(screen.chat, endsWith('$token (y)'));
    screen.expectText('The show condition is false for this sample.');
  });

  test('the show condition is for Advanced', () async {
    final ScreenDriver simple = await _open(_emoji());
    expect(simple.group('Visibility'), isNull);
    final ScreenDriver advanced = await _open(
      _emoji(),
      mode: EditorMode.advanced,
    );
    expect(advanced.group('Visibility'), isNotNull);
  });

  test('a glyph that is missing or wrong is named at its field', () async {
    final ScreenDriver screen = await _open(_emoji());
    await screen.edit('Glyph', '');
    screen.expectText('Gloss rejects an emoji document without one');
    await screen.edit('Glyph', 'U+110000;');
    screen
      ..expectText('Not every U+ escape names a code point')
      ..expectNothingWrong();
  });
}
