import 'package:arcane_ui/workbench.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'code_screen.dart';
import 'rows_screen.dart';

const String _marker = '''
{
  "schemaVersion": 1,
  "revision": 1,
  "anchor": {"world": "world", "x": 0, "y": 64, "z": 0},
  "label": "Shop",
  "color": "#FFAA00",
  "hideWithin": 4,
  "show": "true"
}
''';

const String _kept = 'gloss.code.${Workspace.storageKey}';

Future<ScreenDriver> _open({double width = 1440, bool touch = false}) =>
    openCode(
      WorkspaceDocKind.marker,
      text: _marker,
      width: width,
      touch: touch,
    );

void main() {
  group('Typing', () {
    test('changes the document with Apply, as one step', () async {
      final ScreenDriver screen = await _open();
      expect(screen.control('Apply'), isNull);
      await screen.putCaretAfter('"Sh');
      await screen.write('ip sh');

      expect(screen.value('label'), 'Shop');
      await screen.press('Apply');
      expect(screen.value('label'), 'Ship shop');
      expect(screen.file, _marker.replaceFirst('Shop', 'Ship shop'));
      expect(screen.control('Apply'), isNull);

      await screen.undo();
      expect(screen.file, _marker);
      expect(screen.code, _marker);
    });

    test('is applied with the key for saving', () async {
      final ScreenDriver screen = await _open();
      await screen.putCaretAfter('"hideWithin": 4');
      await screen.write('0');
      await screen.key('s', mod: true);
      expect(screen.value('hideWithin'), 40);
    });

    test('back to the text of the document leaves nothing to apply', () async {
      final ScreenDriver screen = await _open();
      await screen.putCaretAfter('Shop');
      await screen.write('s');
      expect(screen.control('Apply'), isNotNull);
      await screen.key('Backspace');
      expect(screen.code, _marker);
      expect(screen.control('Apply'), isNull);
    });

    test('stays when it cannot be applied, and says why', () async {
      final ScreenDriver screen = await _open();
      await screen.putCaretAfter('"#FFAA00"');
      await screen.write(' 5');
      final String typed = screen.code;

      await screen.press('Apply');
      expect(screen.code, typed);
      expect(screen.file, _marker);
      screen.expectText('Cannot be applied: Not valid JSON at line 6');

      await screen.putCaretAfter('"#FFAA00" 5');
      await screen.key('Backspace');
      await screen.wait(const Duration(milliseconds: 400));
      expect(screen.shows('Cannot be applied'), isFalse);
    });

    test('of another kind of file is refused in its words', () async {
      final ScreenDriver screen = await openCode(
        WorkspaceDocKind.containerPreview,
      );
      final String before = screen.file;
      await screen.writeAll('{"components": []}');
      await screen.press('Apply');
      expect(screen.file, before);
      expect(screen.code, '{"components": []}');
      screen.expectText('Cannot be applied: That is not a container-preview');
    });
  });

  test('a text that is no JSON says where, and leads there', () async {
    final ScreenDriver screen = await _open();
    await screen.putCaretAfter('"hideWithin": ');
    await screen.write('x');
    await screen.putCaret(0);
    await screen.wait(const Duration(milliseconds: 400));
    expect(screen.enabled('Format'), isFalse);

    await screen.press('Not valid JSON at line 7');
    expect(screen.before, '  "hideWithin": ');
    expect(screen.isInCode, isTrue);
  });

  test('Format indents anew and is not applied by itself', () async {
    final ScreenDriver screen = await _open();
    await screen.writeAll('{"schemaVersion":1,"label":"Shop"}');
    await screen.wait(const Duration(milliseconds: 400));
    await screen.putCaretAfter('"Sh');
    await screen.press('Format');

    expect(screen.code, startsWith('{\n  "schemaVersion": 1,\n  "label"'));
    expect(screen.before, '  "label": "Sh');
    expect(screen.file, _marker);
    expect(screen.enabled('Format'), isFalse);
  });

  test('Revert takes the document again, and Undo the typed text', () async {
    final ScreenDriver screen = await _open();
    await screen.putCaretAfter('Shop');
    await screen.write(' two');
    await screen.press('Revert');
    expect(screen.code, _marker);
    expect(screen.control('Apply'), isNull);

    await screen.press('Undo');
    expect(screen.code, contains('"Shop two"'));
    await screen.press('Apply');
    expect(screen.value('label'), 'Shop two');
  });

  test(
    'a change from elsewhere shows, with the caret at its setting',
    () async {
      final ScreenDriver screen = await _open();
      await screen.putCaretAfter('"hideWithin": ');
      await screen.put(<String, Object?>{'label': 'A much longer name'});
      expect(screen.code, contains('A much longer name'));
      expect(screen.before, '  "hideWithin": ');
    },
  );

  group('Text that was not applied', () {
    test('waits while another document is open', () async {
      final ScreenDriver screen = await openCode(
        WorkspaceDocKind.marker,
        text: _marker,
        beside: <WorkspaceDocKind>[WorkspaceDocKind.hologram],
      );
      await screen.putCaretAfter('Shop');
      await screen.write(' two');
      await screen.press('hologram');
      await screen.press('Back to marker');
      expect(screen.code, contains('"Shop two"'));
      screen.expectText('Restored text that was not applied');

      await screen.write('!');
      expect(screen.shows('Restored text that was not applied'), isFalse);
    });

    test('is there again after a reload, until it is reverted', () async {
      final ScreenDriver first = await _open();
      await first.writeAll('{ "label": "Mar');
      first.page.run(first.host.exit);
      final ScreenDriver again = await ScreenDriver.open(host: first.host);
      await again.press('Code');
      expect(again.code, '{ "label": "Mar');
      expect(again.enabled('Apply'), isTrue);
      await again.press('Revert');
      again.page.run(again.host.exit);
      expect(again.host.session.read(_kept), isNull);
      final ScreenDriver last = await ScreenDriver.open(host: first.host);
      await last.press('Code');
      expect(last.code, contains('"label": "Shop"'));
    });

    test('is kept over a document that changed', () async {
      final ScreenDriver screen = await _open();
      await screen.putCaretAfter('Shop');
      await screen.write(' two');
      await screen.put(<String, Object?>{'hideWithin': 9});
      screen.expectText('The document changed elsewhere');
      expect(screen.code, contains('"Shop two"'));

      await screen.press('Keep mine');
      expect(screen.shows('The document changed elsewhere'), isFalse);
      await screen.press('Apply');
      expect(screen.value('label'), 'Shop two');
      expect(screen.value('hideWithin'), 4);
    });

    test('goes for the document that changed', () async {
      final ScreenDriver screen = await _open();
      await screen.putCaretAfter('Shop');
      await screen.write(' two');
      await screen.put(<String, Object?>{'hideWithin': 9});
      await screen.press('Load it');
      expect(screen.code, screen.file);
      expect(screen.value('hideWithin'), 9);
    });
  });

  group('Places', () {
    test('the caret has a line and a column', () async {
      final ScreenDriver screen = await _open();
      await screen.putCaretAfter('"color"');
      expect(screen.control('Go to line, 6:10'), isNotNull);
    });

    test('a line is reached by its number', () async {
      final ScreenDriver screen = await _open();
      await screen.putCaret(0);
      await screen.key('g', mod: true);
      expect(screen.focusedName, 'Go to line');
      await screen.type('Go to line', '5');
      await screen.key('Enter');
      expect(screen.control('Go to line, 5:1'), isNotNull);
      expect(screen.isInCode, isTrue);

      await screen.key('g', mod: true);
      await screen.key('Escape');
      expect(screen.isInCode, isTrue);
      expect(screen.control('Go to line, 5:1'), isNotNull);
    });

    test('Code opens where it was left', () async {
      final ScreenDriver screen = await _open();
      await screen.putCaretAfter('"color"');
      await screen.press('Properties');
      await screen.press('Code');
      expect(screen.control('Go to line, 6:10'), isNotNull);
    });

    test('a part leads to its place in the text', () async {
      final ScreenDriver screen = await openCode(WorkspaceDocKind.menu);
      await screen.press('Contents');
      final Object? second = screen.value('components[1].id');
      await screen.press('$second');
      expect(screen.code.substring(screen.caret), startsWith('{'));
      expect(
        screen.code.substring(screen.caret, screen.caret + 80),
        contains('"$second"'),
      );
      expect(screen.isInCode, isTrue);
    });

    test('a part can be shown in Code from Properties', () async {
      final ScreenDriver screen = await openCode(WorkspaceDocKind.menu);
      await screen.press('Properties');
      final Object? second = screen.value('components[1].id');
      await screen.press('Contents');
      await screen.press('$second');
      await screen.press('More, $second');
      expect(screen.menuItems, contains('Show in Code'));
      await screen.press('Show in Code');
      expect(screen.control('Format'), isNotNull);
      expect(
        screen.code.substring(screen.caret, screen.caret + 80),
        contains('"$second"'),
      );
    });

    test('a phone keeps its keyboard away', () async {
      final ScreenDriver screen = await _open(width: 390, touch: true);
      expect(screen.isInCode, isFalse);
    });
  });

  group('The meaning of a key', () {
    test('shows with its key at the caret and goes with Escape', () async {
      final ScreenDriver screen = await _open();
      await screen.putCaretAfter('"hideWithin": 4');
      await screen.key('i', mod: true);
      expect(screen.card, contains(r'$.hideWithin'));
      await screen.key('Escape');
      expect(screen.card, isNull);
      expect(screen.isInCode, isTrue);
    });

    test('goes when somebody types', () async {
      final ScreenDriver screen = await _open();
      await screen.putCaretAfter('"hideWithin": 4');
      await screen.press('Explain the key');
      expect(screen.card, isNotNull);
      await screen.write('2');
      expect(screen.card, isNull);
    });
  });

  test('nobody can type while another tab edits the workspace', () async {
    final ScreenDriver screen = await _open();
    screen.page.run(() {
      screen.session.open!.waiting = true;
      screen.store.notifyListeners();
    });
    await screen.settle();
    expect(screen.page.widgets<WorkCode>().single.readOnly, isTrue);
    expect(screen.enabled('Format'), isFalse);
  });
}
