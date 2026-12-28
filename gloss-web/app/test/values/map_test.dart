import 'package:arcane_ui_test/arcane_ui_test.dart' show PageFind;
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/rows/plain_rows.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/state/editor_store.dart' show EditorStoreWrites;
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/value/value_rows.dart';
import 'package:test/test.dart';

import '../support/screen_driver.dart';
import 'rows_screen.dart';

const String _script = 'presentation.script.vars';

RowSpec _text(JsonPath path) => TextRow(path, null);

Future<ScreenDriver> _names(
  MapNames names,
  String key,
  Map<String, Object?> entries,
) => openRows(
  WorkspaceDocKind.names,
  <RowSpec>[
    MapRows(
      JsonPath(key),
      const Words('Names of it'),
      names: names,
      value: _text,
    ),
  ],
  json: <String, Object?>{key: entries},
);

void main() {
  test('an entry gets a name, a value, another name and goes', () async {
    final ScreenDriver screen = await _names(
      MapNames.world,
      'worlds',
      <String, Object?>{'world': 'Home'},
    );
    await screen.edit('world', 'Overworld');
    expect(screen.value('worlds.world'), 'Overworld');
    await screen.edit('Add', 'Mines');
    expect(screen.isWritten('worlds.Mines'), isTrue);
    await screen.press('Rename Mines');
    await screen.edit('Name', 'mines_2');
    expect(screen.isWritten('worlds.Mines'), isFalse);
    expect(screen.isWritten('worlds.mines_2'), isTrue);
    await screen.press('Delete world');
    expect(screen.isWritten('worlds.world'), isFalse);
    await screen.press('Undo');
    expect(screen.value('worlds.world'), 'Overworld');
    screen.page.mustBeSound();
  });

  test('names of the game are written as the file has them', () async {
    final ScreenDriver screen = await _names(
      MapNames.material,
      'materials',
      <String, Object?>{},
    );
    await screen.until(() => screen.session.catalogs.loaded);
    await screen.type('Add', 'minecraft:Diamond Sword');
    await screen.key('Enter');
    expect(screen.value('materials.diamond_sword'), 'Diamond Sword');
  });

  test('a name that is there or that cannot be one is refused', () async {
    final ScreenDriver screen = await openRows(
      WorkspaceDocKind.containerPreview,
      <RowSpec>[
        const MapRows(
          JsonPath('vars'),
          Words('Variables'),
          names: MapNames.variable,
          value: _text,
        ),
      ],
      json: <String, Object?>{
        'vars': <String, Object?>{'accent': '#ffffff'},
      },
    );
    await screen.type('Add', 'accent');
    await screen.key('Enter');
    expect(screen.shows('accent is already here.'), isTrue);
    await screen.type('Add', 'my accent');
    await screen.key('Enter');
    expect(screen.shows('Letters, digits and underscore only.'), isTrue);
    await screen.type('Add', 'size');
    await screen.key('Enter');
    expect(screen.value('vars.size'), 0);
  });

  group('entries in an order', () {
    Future<ScreenDriver> script(int count) async {
      final ScreenDriver screen = await openRows(
        WorkspaceDocKind.realDrops,
        const <RowSpec>[
          MapRows(
            JsonPath(_script),
            Words('Variables'),
            names: MapNames.variable,
            value: _text,
            limit: 4,
            ordered: true,
          ),
        ],
      );
      // As if the file had them when it was opened.
      screen.session.open!.store.writeAuthored('file', <String, Object?>{
        'schemaVersion': 4,
        'presentation': <String, Object?>{
          'script': <String, Object?>{
            'vars': <String, Object?>{
              for (int at = 0; at < count; at++) 'v$at': '$at',
            },
          },
        },
      });
      await screen.settle();
      return screen;
    }

    List<String> shown(ScreenDriver screen) => <String>[
      for (final PageFind one in screen.controls)
        if (one.name.startsWith('More, ')) one.name.substring(6),
    ];

    List<String> names(ScreenDriver screen) =>
        (const JsonPath(_script).read(screen.session.open!.store.authoredJson)!
                as Map<String, Object?>)
            .keys
            .toList();

    test('move with the keys and with the menu', () async {
      final ScreenDriver screen = await script(3);
      await screen.focus('v2');
      await screen.key('ArrowUp', alt: true);
      expect(names(screen), <String>['v0', 'v2', 'v1']);
      expect(shown(screen), names(screen));
      expect(screen.focusedName, 'v2');
      // A row knows its neighbors by their places, which a browser gives them.
      screen.page.button(RegExp(r'^v\d$')).stack(28);
      await screen.press('More, v0');
      await screen.press('Move down');
      expect(names(screen), <String>['v2', 'v0', 'v1']);
      expect(shown(screen), names(screen));
      await screen.undo();
      await screen.undo();
      expect(names(screen), <String>['v0', 'v1', 'v2']);
      expect(shown(screen), names(screen));
      screen.page.mustBeSound();
    });

    test('go with Delete', () async {
      final ScreenDriver screen = await script(3);
      await screen.focus('v1');
      await screen.key('Delete');
      expect(names(screen), <String>['v0', 'v2']);
      expect(screen.focusedName, 'v2');
    });

    test('open in place, take another name and go', () async {
      final ScreenDriver screen = await script(3);
      await screen.press('v1');
      expect(screen.focusedName, 'v1');
      await screen.key('5');
      await screen.press('More, v1');
      await screen.press('Rename');
      await screen.type('Name', 'speed');
      await screen.key('Enter');
      expect(names(screen), <String>['v0', 'speed', 'v2']);
      await screen.press('Delete speed');
      expect(names(screen), <String>['v0', 'v2']);
      await screen.press('Undo');
      expect(names(screen), <String>['v0', 'speed', 'v2']);
      screen.page.mustBeSound();
    });

    test('end where the server refuses more', () async {
      final ScreenDriver screen = await script(3);
      await screen.type('Add', 'last');
      await screen.key('Enter');
      expect(names(screen), hasLength(4));
      expect(screen.control('Add'), isNull);
    });
  });

  test('many entries can be searched and come in parts', () async {
    final ScreenDriver screen = await _names(
      MapNames.world,
      'worlds',
      <String, Object?>{for (int at = 0; at < 200; at++) 'w$at': 'World $at'},
    );
    expect(screen.control('w59'), isNotNull);
    expect(screen.control('w60'), isNull);
    await screen.press('140 more');
    expect(screen.control('w60'), isNotNull);
    await screen.type('Search', 'World 19');
    expect(screen.control('w60'), isNull);
    expect(screen.control('w199'), isNotNull);
  });
}
