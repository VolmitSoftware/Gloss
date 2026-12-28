import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';
import 'code_screen.dart';
import 'rows_screen.dart';

const String _marker = '''
{
  "schemaVersion": 1,
  "revision": 1,
  "anchor": {"world": "world", "x": 0, "y": 64, "z": 0},
  "label": "Shop",
  "style": {
    "billboard": "center"
  }
}
''';

Future<ScreenDriver> _open() =>
    openCode(WorkspaceDocKind.marker, text: _marker);

void main() {
  test(
    'a quote where a key belongs offers the keys that are missing',
    () async {
      final ScreenDriver screen = await _open();
      await screen.putCaretAfter('"Shop",');
      await screen.write('\n  "');
      expect(screen.offers.join('\n'), contains('hideWithin'));
      expect(screen.offers.join('\n'), isNot(contains('label ')));

      await screen.write('hide');
      expect(screen.offers.first, startsWith('hideWithin'));
      await screen.key('Enter');
      expect(screen.code, contains('"hideWithin": 0,'));
      expect(screen.offers, isEmpty);
      expect(screen.isInCode, isTrue);
      await screen.press('Apply');
      expect(screen.file, contains('hideWithin'));
    },
  );

  test('a closed value offers what may stand there', () async {
    final ScreenDriver screen = await _open();
    await screen.putCaretAfter('"billboard": "');
    for (int i = 0; i < 'center'.length; i++) {
      await screen.key('Delete');
    }
    await screen.write('v');
    expect(screen.offers.first, startsWith('vertical'));
    await screen.key('Tab');
    expect(screen.code, contains('"billboard": "vertical"'));
    expect(screen.offers, isEmpty);
  });

  test('a free value has no list in the way', () async {
    final ScreenDriver screen = await _open();
    await screen.putCaretAfter('"Shop');
    await screen.write('s');
    expect(screen.offers, isEmpty);
    await screen.key('Enter');
    expect(screen.code, contains('Shops\n'));
  });

  test('Ctrl+Space asks for the list, Escape closes it', () async {
    final ScreenDriver screen = await _open();
    await screen.putCaretAfter('"billboard": ');
    screen.page.press('Control+Space');
    await screen.settle();
    expect(screen.offers, hasLength(greaterThan(2)));
    await screen.key('Escape');
    expect(screen.offers, isEmpty);
    screen.page.press('Control+Space');
    await screen.settle();
    expect(screen.offers, hasLength(greaterThan(2)));

    await screen.putCaretAfter('"label"');
    expect(screen.offers, isEmpty);
  });

  test('a key that was just written goes on with its values', () async {
    final ScreenDriver screen = await _open();
    await screen.putCaretAfter('"Shop",');
    await screen.write('\n"icon": {}');
    await screen.putCaretAfter('"icon": {');
    await screen.write('"ty');
    await screen.key('Enter');
    expect(screen.before, '  "icon": {"type": "');
    await screen.wait(const Duration(milliseconds: 200));
    expect(screen.offers.first, startsWith('text'));
    await screen.key('Enter');
    expect(screen.code, contains('"icon": {"type": "text"}'));
  });

  test('an action inside of others offers what it can have', () async {
    final ScreenDriver screen = await openCode(
      WorkspaceDocKind.behavior,
      text: """
{
  "schemaVersion": 2,
  "revision": 1,
  "on": [{
    "trigger": "join",
    "do": [{
      "type": "if",
      "when": "true",
      "then": [{"type": "sequence", "steps": [{"type": "command"}]}]
    }]
  }]
}
""",
    );
    await screen.putCaretAfter('"type": "command"');
    await screen.write(', "');
    final String offers = screen.offers.join('\n');
    for (final String key in <String>['command', 'source', 'when', 'atTicks']) {
      expect(offers, contains(key));
    }
    await screen.write('sou');
    await screen.key('Enter');
    expect(screen.code, contains('"source": "player"'));
  });

  test('every kind offers its keys', () async {
    final List<String> without = <String>[];
    for (final WorkspaceDocKind kind in fixtureFiles.keys) {
      final ScreenDriver screen = await openCode(kind);
      await screen.writeAll('{}');
      await screen.putCaret(1);
      screen.page.press('Control+Space');
      await screen.settle();
      if (screen.offers.isEmpty) without.add(kind.name);
      screen.page.dispose();
    }
    expect(without, isEmpty);
  });
}
