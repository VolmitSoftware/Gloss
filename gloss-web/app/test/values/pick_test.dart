/// Values that somebody picks: names out of a list, several of them, pictures
/// and the preset of a document.
library;

import 'package:arcane_ui/arcane_ui.dart' show PageFile;
import 'package:arcane_ui_test/arcane_ui_test.dart' show PageFind;
import 'package:gloss_editor/dialogs/images_dialog.dart';
import 'package:gloss_editor/l10n/hui_localizations.dart';
import 'package:gloss_editor/property/json_path.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/value/value_rows.dart';
import 'package:test/test.dart';

import '../library/pictures.dart';
import '../support/memory_host.dart';
import '../support/screen_driver.dart';
import 'rows_screen.dart';

Future<ScreenDriver> _one(
  Catalog catalog, {
  String value = '',
  bool free = false,
  MemoryHost? host,
}) async {
  final ScreenDriver screen = await openRows(
    WorkspaceDocKind.marker,
    <RowSpec>[
      PickRow(
        const JsonPath('beam.material'),
        const Words('Material'),
        catalog: catalog,
        free: free,
      ),
    ],
    json: <String, Object?>{
      'beam': <String, Object?>{'material': value},
    },
    host: host,
  );
  await screen.until(() => screen.session.catalogs.loaded);
  return screen;
}

Future<ScreenDriver> _several({
  Catalog catalog = Catalog.blocks,
  int? limit,
}) async {
  final ScreenDriver screen = await openRows(
    WorkspaceDocKind.containerPreview,
    <RowSpec>[
      NamesRow(
        const JsonPath('match.blocks'),
        const Words('Blocks'),
        catalog: catalog,
        limit: limit,
      ),
    ],
    json: <String, Object?>{
      'match': <String, Object?>{
        'blocks': <Object?>['FURNACE'],
      },
    },
  );
  await screen.until(() => screen.session.catalogs.loaded);
  return screen;
}

List<String> _offers(ScreenDriver screen) => <String>[
  for (final PageFind option in screen.page.role('option').all) option.words,
];

void main() {
  test('a document is chosen by its id however many are called like it', () async {
    final ScreenDriver screen = await _one(Catalog.menus);
    final EditorStore store = screen.session.open!.store;
    final String marker = screen.session.open!.workspace.activeId!;
    screen.page.run(() {
      for (int index = 0; index < 80; index++) {
        store.newMenuDocumentFromJson(
          name: 'shop',
          runtimeId: 'shop-$index',
          json: '{"components": []}',
        );
      }
      store.newMenuDocumentFromJson(
        name: 'Front page',
        runtimeId: 'shop',
        json: '{"components": []}',
      );
      store.openDocument(marker);
    });
    await screen.settle();
    await screen.focus('Material');
    await screen.type('Material', 'shop');
    expect(_offers(screen).first, startsWith('shop'));
    expect(_offers(screen).first, contains('Front page'));
    await screen.key('Enter');
    expect(screen.value('beam.material'), 'shop');
  });

  group('a name', () {
    test('is one of thousands and found with the arrow keys', () async {
      final ScreenDriver screen = await _one(
        Catalog.items,
        value: 'minecraft:stone',
      );
      await screen.focus('Material');
      expect(_offers(screen).first, 'minecraft:stone');
      expect(_offers(screen).length, lessThan(500));
      await screen.type('Material', 'oak_l');
      expect(_offers(screen), contains('oak_log'));
      await screen.key('ArrowDown');
      final String second = _offers(screen)[1];
      await screen.key('Enter');
      expect(screen.value('beam.material'), endsWith(second));
      await screen.undo();
      expect(screen.value('beam.material'), 'minecraft:stone');
    });

    test('that nobody has is refused and leaves the file alone', () async {
      final ScreenDriver screen = await _one(Catalog.animations, value: 'spin');
      final String before = screen.file;
      await screen.type('Material', 'nowhere');
      await screen.key('Enter');
      screen.expectText('No entry is called "nowhere"');
      expect(screen.file, before);
      await screen.key('Escape');
      expect(screen.shows('No entry is called "nowhere"'), isFalse);
      expect(screen.page.role('combobox', 'Material').value, 'spin');
    });

    test('of a newer server can be used where that is allowed', () async {
      final ScreenDriver screen = await _one(Catalog.items, free: true);
      await screen.type('Material', 'mymod:lamp');
      screen.expectText('Use "mymod:lamp"');
      await screen.key('Enter');
      expect(screen.value('beam.material'), 'mymod:lamp');
    });

    test('an entity is called by its id in every language', () async {
      final MemoryHost host = MemoryHost();
      host.storage.setItem(huiLocaleStorageKey, 'de_DE');
      final ScreenDriver screen = await _one(
        Catalog.entities,
        value: 'minecraft:parrot',
        host: host,
      );
      expect(screen.session.locale, 'de_DE');
      expect(
        screen.page.role('combobox').value,
        'minecraft:parrot',
        reason: screen.page.outline,
      );
    });
  });

  group('several names', () {
    test('are added one by one or pasted, and go one by one', () async {
      final ScreenDriver screen = await _several();
      await screen.type('Blocks', 'blast_furnace, smoker');
      await screen.key('Enter');
      expect(screen.value('match.blocks'), <Object?>[
        'FURNACE',
        'BLAST_FURNACE',
        'SMOKER',
      ]);
      await screen.press('Remove BLAST_FURNACE');
      expect(screen.value('match.blocks'), <Object?>['FURNACE', 'SMOKER']);
      await screen.undo();
      expect(screen.value('match.blocks'), isNot(contains('SMOKER')));
    });

    test('are added with the plus behind the field as well', () async {
      final ScreenDriver screen = await _several();
      expect(screen.enabled('Add'), isFalse);
      await screen.type('Blocks', 'mymod_lamp');
      await screen.leave();
      // Nobody knows this name, so it is not taken by leaving the field.
      expect(screen.value('match.blocks'), <Object?>['FURNACE']);
      await screen.press('Add');
      expect(screen.value('match.blocks'), <Object?>['FURNACE', 'MYMOD_LAMP']);
      expect(screen.enabled('Add'), isFalse);
    });

    test('are there once, and not more than the server takes', () async {
      final ScreenDriver screen = await _several(limit: 2);
      await screen.type('Blocks', 'furnace');
      await screen.key('Enter');
      screen.expectText('FURNACE is already here.');
      await screen.type('Blocks', 'smoker, chest');
      await screen.key('Enter');
      screen.expectText('At most 2');
      expect(screen.value('match.blocks'), <Object?>['FURNACE']);
      await screen.type('Blocks', 'smoker');
      await screen.key('Enter');
      expect(screen.value('match.blocks'), <Object?>['FURNACE', 'SMOKER']);
      expect(screen.shows('At most 2'), isFalse);
    });
  });

  group('a picture', () {
    Future<ScreenDriver> open({bool several = false}) =>
        openRows(WorkspaceDocKind.motd, <RowSpec>[
          ImageRow(
            JsonPath(several ? 'icons' : 'icon'),
            const Words('Icon'),
            several: several,
          ),
        ], host: MemoryHost(images: const PngImages()));

    test('is uploaded into the workspace and named in the file', () async {
      final ScreenDriver screen = await open();
      screen.page.desk.picks.add(<PageFile>[
        PageFile.memory('coin.png', onePixel),
      ]);
      await screen.press('Upload');
      await screen.until(() => screen.value('icon') != null);
      expect(screen.value('icon'), 'coin.png');
      expect(screen.session.open!.images.byPath('coin.png'), isNotNull);
      await screen.undo();
      expect(screen.isWritten('icon'), isFalse);
    });

    test('is chosen from the ones that are there', () async {
      final ScreenDriver screen = await open();
      await screen.press('Choose an image');
      expect(screen.page.widgets<ImagesDialog>(), hasLength(1));
    });

    test('of several are one step, and move', () async {
      final ScreenDriver screen = await open(several: true);
      screen.page.desk.picks.add(<PageFile>[
        PageFile.memory('one.png', onePixel),
        PageFile.memory('two.png', onePixel),
      ]);
      await screen.press('Upload');
      await screen.until(() => screen.value('icons') != null);
      expect(screen.value('icons'), <Object?>['one.png', 'two.png']);
      await screen.press('More, 2. two.png');
      await screen.press('Move up');
      expect(screen.value('icons'), <Object?>['two.png', 'one.png']);
      await screen.undo();
      await screen.undo();
      expect(screen.isWritten('icons'), isFalse);
    });
  });

  group('a preset', () {
    Future<ScreenDriver> open({
      List<WorkspaceDocKind> beside = const <WorkspaceDocKind>[
        WorkspaceDocKind.presets,
      ],
    }) => openRows(WorkspaceDocKind.scoreboard, const <RowSpec>[
      PresetRow(JsonPath('preset'), Words('Preset')),
    ], beside: beside);

    // What the presets fill in is there as well, but not the name of one.
    Map<String, Object?> authored(ScreenDriver screen) =>
        screen.session.open!.store.authoredJson;

    test('comes from the presets of the workspace', () async {
      final ScreenDriver screen = await open();
      await screen.choose('Preset', 'event');
      expect(authored(screen)['preset'], 'event');
      await screen.choose('Preset', 'Collection defaults only');
      expect(authored(screen).containsKey('preset'), isFalse);
    });

    test('has no row while there is none', () async {
      final ScreenDriver screen = await open(
        beside: const <WorkspaceDocKind>[],
      );
      expect(screen.control('Preset'), isNull);
    });
  });
}
