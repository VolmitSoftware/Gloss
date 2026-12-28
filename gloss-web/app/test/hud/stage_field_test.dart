/// The fields that are drawn on the player's screen.
library;

import 'package:gloss_editor/stage/hud/hud_mark.dart';
import 'package:gloss_editor/stage/hud/hud_font.dart';
import 'package:gloss_editor/stage/hud/parts/chat.dart';
import 'package:gloss_editor/stage/hud/parts/dialog.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'hud_marks.dart';
import 'hud_screen.dart';

final HudFont _font = clientFont(symbols: false);

/// The place and the colour of everything that is filled in a field at 0, 0.
List<(int, int, int)> _filled(HudTyped typed, {int height = 26}) {
  final HudSheet sheet = HudSheet(_font, 320, 240);
  HudField('field', typed, width: 100, height: height).lay(sheet, 0, 0);
  return <(int, int, int)>[
    for (final HudFill fill in sheet.marks.whereType<HudFill>())
      (fill.x, fill.y, fill.width),
  ];
}

void main() {
  const String words = 'one two three four five\nsix';

  test('the caret of a high field stands where the next letter comes', () {
    expect(_filled(const HudTyped(words, caret: 0)), <(int, int, int)>[
      (4, 3, 1),
    ]);
    final int start = words.indexOf('four');
    expect(_filled(HudTyped(words, caret: start + 2)), <(int, int, int)>[
      (4 + _font.widthOf('fo'), 12, 1),
    ]);
    // The third line comes into sight, so it stands as the second.
    expect(
      _filled(const HudTyped(words, caret: words.length - 1)),
      <(int, int, int)>[(4 + _font.widthOf('si'), 12, 1)],
    );
    // Behind the last letter it is a letter itself.
    expect(_filled(const HudTyped(words, caret: words.length)), isEmpty);
  });

  test('what is selected is marked in every line', () {
    final List<(int, int, int)> marks = _filled(
      const HudTyped(words, anchor: 4, caret: words.length),
      height: 40,
    );
    expect(marks.map(((int, int, int) mark) => mark.$2), <int>[4, 13, 22]);
    expect(marks.first.$1, 4 + _font.widthOf('one '));
  });

  test('the chat takes 256 letters and leaves out the rest', () async {
    final ScreenDriver screen = await openHud(
      WorkspaceDocKind.emoji,
      <String, Object?>{
        'schemaVersion': 1,
        'revision': 1,
        'enabled': true,
        'text': 'x',
        'trigger': '',
      },
    );
    await screen.type('Message', 'a' * 300);
    expect(screen.onScreen.chat!.typed!.text, 'a' * 256);
    await screen.type('Message', 'b');
    expect(screen.onScreen.chat!.typed!.text, 'b');
  });
}
