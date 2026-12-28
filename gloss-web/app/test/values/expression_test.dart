/// Conditions, expressions and what the insert button puts into a text.
library;

import 'package:arcane_ui/arcane_ui.dart' show BoxReading, CaretField;
import 'package:arcane_ui_test/arcane_ui_test.dart' show PageFind;
import 'package:gloss_editor/l10n/hui_localizations.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/rows/text_rows.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/value/value_rows.dart';
import 'package:test/test.dart';

import '../support/memory_host.dart';
import '../support/screen_driver.dart';
import 'rows_screen.dart';

Future<ScreenDriver> _open({Object? show, String label = 'Shop'}) async {
  final ScreenDriver screen = await openRows(
    WorkspaceDocKind.marker,
    const <RowSpec>[
      ConditionRow(JsonPath('show'), Words('Show condition')),
      TextRow(JsonPath('label'), Words('Label'), preview: true),
    ],
    json: <String, Object?>{'show': ?show, 'label': label},
  );
  await screen.until(() => screen.session.catalogs.loaded);
  return screen;
}

List<String> _offers(ScreenDriver screen) => <String>[
  for (final PageFind option in screen.page.role('option').all) option.words,
];

void main() {
  test('a condition is written once it is whole and left', () async {
    final ScreenDriver screen = await _open(show: 'true');
    // The first word alone could be read, and says something else.
    await screen.type('Show condition', 'viewer.level');
    await screen.type('Show condition', 'viewer.level >');
    await screen.leave();
    expect(screen.value('show'), 'true');
    expect(screen.shows('at position'), isTrue);
    await screen.type('Show condition', 'viewer.level > 10');
    expect(screen.value('show'), 'true');
    await screen.key('Enter');
    expect(screen.value('show'), 'viewer.level > 10');
    expect(screen.shows('at position'), isFalse);
    expect(screen.shows('for the sample'), isTrue);
    await screen.edit('Show condition', '');
    expect(screen.isWritten('show'), isFalse);
  });

  test('Escape gives the last condition back', () async {
    final ScreenDriver screen = await _open(show: 'viewer.level > 10');
    await screen.type('Show condition', 'viewer.level >');
    await screen.key('Escape');
    await screen.key('Escape');
    expect(
      screen.page.role('textbox', 'Show condition').value,
      'viewer.level > 10',
    );
    expect(screen.shows('at position'), isFalse);
  });

  test('names and functions are offered with what they say now', () async {
    final ScreenDriver screen = await _open(show: 'true');
    await screen.type('Show condition', 'viewer.lev');
    expect(_offers(screen).first, contains('viewer.level'));
    await screen.key('Enter');
    expect(screen.page.role('textbox', 'Show condition').value, 'viewer.level');
    await screen.wait(const Duration(milliseconds: 200));
    await screen.type('Show condition', 'clam');
    await screen.key('Enter');
    expect(
      screen.page.role('textbox', 'Show condition').value,
      startsWith('clamp('),
    );
  });

  test('a tag goes around the words that are selected', () async {
    final ScreenDriver screen = await _open();
    await screen.focus('Label');
    screen.page.press('Mod+a');
    await screen.settle();
    await screen.press('Insert');
    await screen.press('Bold');
    expect(screen.value('label'), '<bold>Shop</bold>');
    await screen.focus('Label');
    screen.page.press('Mod+a');
    await screen.key('i', mod: true);
    expect(screen.value('label'), '<italic><bold>Shop</bold></italic>');
  });

  test('a colour is written once, before the words', () async {
    final ScreenDriver screen = await _open();
    await screen.focus('Label');
    screen.page.press('Mod+a');
    await screen.settle();
    await screen.press('Insert');
    await screen.edit('Color', '#FF8800');
    expect(screen.value('label'), '<#ff8800>Shop');
    await screen.undo();
    expect(screen.value('label'), 'Shop');
  });

  test('a placeholder is found by its name', () async {
    final ScreenDriver screen = await _open(label: '');
    await screen.focus('Label');
    await screen.press('Insert');
    const String search = 'Search placeholders, animations and emoji';
    await screen.type(search, 'player_name');
    expect(_offers(screen).first, contains('player_name'));
    await screen.key('Enter');
    expect(screen.value('label'), '%player_name%');
  });

  test('names and conditions read from the left in Hebrew', () async {
    final MemoryHost host = MemoryHost();
    host.storage.setItem(huiLocaleStorageKey, 'he_IL');
    final ScreenDriver screen = await openRows(
      WorkspaceDocKind.marker,
      const <RowSpec>[
        ConditionRow(JsonPath('show'), Words('Show condition')),
        PickRow(
          JsonPath('beam.material'),
          Words('Material'),
          catalog: Catalog.blocks,
        ),
        TextRow(JsonPath('label'), Words('Label'), preview: true),
      ],
      host: host,
    );
    expect(screen.session.isRightToLeft, isTrue);
    List<BoxReading?> readings() => <BoxReading?>[
      for (final CaretField field in screen.page.widgets<CaretField>())
        field.reading,
    ];
    expect(readings(), everyElement(BoxReading.leftToRight));
    // A text of the game runs like its own words.
    await screen.edit(const Words('Label').text, '&aשוק');
    expect(readings(), <BoxReading>[
      BoxReading.leftToRight,
      BoxReading.leftToRight,
      BoxReading.rightToLeft,
    ]);
  });
}
