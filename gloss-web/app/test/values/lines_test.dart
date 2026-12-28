import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/rows/plain_rows.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/value/value_rows.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'rows_screen.dart';

const LinesRow _lines = LinesRow(
  JsonPath('lines'),
  Words('Lines'),
  textKey: 'text',
  icons: true,
  lineRows: <RowSpec>[
    NumberRow(
      JsonPath('scale'),
      Words('Scale'),
      rule: NumberRule(min: .01, max: 64, optional: true),
    ),
    ConditionRow(JsonPath('show'), Words('Show condition')),
  ],
);

Future<ScreenDriver> _open([List<Object?>? lines]) => openRows(
  WorkspaceDocKind.hologram,
  <RowSpec>[_lines],
  json: lines == null ? null : <String, Object?>{'lines': lines},
);

void main() {
  test('a line opens, is typed over, and stays a plain text', () async {
    final ScreenDriver screen = await _open();
    await screen.press('1. Market');
    await screen.type('Line 1', '&aFresh');
    expect(screen.value('lines'), <Object?>[
      '&aFresh',
      '&7Trade supplies here',
    ]);
    await screen.undo();
    expect(screen.value('lines[0]'), '&6Market');
    screen.page.mustBeSound();
  });

  test('the key of the list of shortcuts adds a line after this one', () async {
    final ScreenDriver screen = await _open();
    await screen.press('1. Market');
    await screen.key('Enter', mod: true);
    expect(screen.value('lines'), <Object?>[
      '&6Market',
      '',
      '&7Trade supplies here',
    ]);
    expect(screen.focusedName, 'Line 2');
  });

  test('Enter starts the next line, Backspace deletes an empty one', () async {
    final ScreenDriver screen = await _open();
    await screen.press('1. Market');
    expect(screen.focusedName, 'Line 1');
    await screen.key('Enter');
    expect(screen.value('lines'), <Object?>[
      '&6Market',
      '',
      '&7Trade supplies here',
    ]);
    expect(screen.focusedName, 'Line 2');
    await screen.key('Backspace');
    expect(screen.value('lines'), <Object?>[
      '&6Market',
      '&7Trade supplies here',
    ]);
    expect(screen.focusedName, 'Line 1');
    await screen.key('ArrowDown');
    expect(screen.focusedName, 'Line 2');
  });

  test('a scale makes an object of a line, and Reset a text again', () async {
    final ScreenDriver screen = await _open();
    await screen.press('1. Market');
    await screen.edit('Scale', '2');
    expect(screen.value('lines[0]'), <String, Object?>{
      'text': '&6Market',
      'scale': 2,
    });
    await screen.press('Reset Scale');
    expect(screen.value('lines[0]'), '&6Market');
  });

  test('another type keeps the scale, and going back the text', () async {
    final ScreenDriver screen = await _open(<Object?>[
      <String, Object?>{'text': '&6Market', 'scale': 2},
    ]);
    await screen.press('1. Market');
    await screen.choose('Type', 'Block');
    expect(screen.value('lines[0]'), <String, Object?>{
      'block': 'minecraft:stone',
      'scale': 2,
    });
    await screen.choose('Type', 'Text');
    expect(screen.value('lines[0]'), <String, Object?>{
      'text': '&6Market',
      'scale': 2,
    });
  });

  test('a missing animation is named', () async {
    final ScreenDriver screen = await _open(<Object?>['|animation.gone|']);
    expect(screen.page.outline, contains('missing animation.gone'));
    await screen.press('1. |animation.gone|');
    expect(screen.shows('No animation is called "gone"'), isTrue);
  });

  test('lines are added, deleted and come back with undo', () async {
    final ScreenDriver screen = await _open(<Object?>[]);
    expect(screen.shows('Nothing here yet'), isTrue);
    await screen.press('Add line');
    await screen.type('Line 1', 'One');
    expect(screen.value('lines'), <Object?>['One']);
    await screen.press('Delete 1. One');
    expect(screen.value('lines'), <Object?>[]);
    await screen.press('Undo');
    expect(screen.value('lines'), <Object?>['One']);
  });
}
