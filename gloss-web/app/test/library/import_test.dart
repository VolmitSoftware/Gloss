/// Import: every kind of file in one list, what is added or replaced, and one
/// Undo for all of it.
library;

import 'dart:convert';

import 'package:arcane_ui/arcane_ui.dart' show PageFile;
import 'package:gloss_editor/dialogs/dialogs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/state/workspace_bundle.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/memory_server.dart';
import '../support/screen_driver.dart';
import 'pictures.dart';

const String _catalog =
    '{"items":[{"provider":"nexo","id":"gem","name":"Gem","material":"diamond"},'
    '{"provider":"oraxen","id":"blade"}]}';

PageFile _text(String name, String text) =>
    PageFile.memory(name, utf8.encode(text));

Future<ScreenDriver> _local({
  List<WorkspaceDocKind> kinds = const <WorkspaceDocKind>[
    WorkspaceDocKind.menu,
  ],
  EditorMode mode = EditorMode.advanced,
  double width = 1440,
}) async => ScreenDriver.open(
  host: await fixtureHost(
    kinds: kinds,
    host: MemoryHost(images: const PngImages()),
  ),
  mode: mode,
  width: width,
);

Future<void> _import(ScreenDriver screen, List<PageFile> files) async {
  screen.page.run(() => screen.session.dialogs.import(files: files));
  await screen.until(
    () =>
        screen.page.widgets<ImportDialog>().isNotEmpty &&
        !screen.shows('Reading'),
  );
}

/// The file that Export makes of a workspace with [kinds].
Future<String> _bundle(List<WorkspaceDocKind> kinds) async {
  final ScreenDriver other = await _local(kinds: kinds);
  return encodeWorkspaceBundle(
    other.session.open!.workspace,
    other.session.open!.images,
  );
}

void main() {
  test('four kinds of files at once, and one Undo', () async {
    final String bundle = await _bundle(const <WorkspaceDocKind>[
      WorkspaceDocKind.scoreboard,
      WorkspaceDocKind.motd,
    ]);
    final ScreenDriver screen = await _local();
    final EditorSession session = screen.session;
    final Workspace workspace = session.open!.workspace;
    await _import(screen, <PageFile>[
      _text('spawn.json', fixtureText(WorkspaceDocKind.hologram)),
      _text('gloss-workspace.json', bundle),
      _text('custom-items.json', _catalog),
      PageFile.memory('star.png', onePixel),
      _text('notes.json', '{"shopping":true}'),
    ]);
    screen
      ..expectText('Hologram')
      ..expectText('Workspace, 2 documents')
      ..expectText('Custom item catalog, 2 items, nexo, oraxen')
      ..expectText('That JSON is not a supported Gloss runtime document.');
    await screen.press('Import 4 files');
    await screen.until(() => !screen.shows('Reading'));
    await screen.until(() => workspace.docs.length == 4);
    await screen.settle();
    expect(session.catalogs.customItems.items, hasLength(2));
    expect(session.open!.images.images, hasLength(1));
    expect(
      screen.page.widgets<ImportDialog>(),
      isEmpty,
      reason: 'A file that is none does not hold the dialog.',
    );

    await screen.press('Undo');
    await screen.settle();
    expect(workspace.docs, hasLength(1));
    expect(session.catalogs.customItems.isEmpty, isTrue);
    expect(session.open!.images.images, isEmpty);
  });

  test('a document says what tells it from another one', () async {
    final ScreenDriver screen = await _local();
    final String taken = screen.session.open!.workspace.active!.runtimeId!;
    await _import(screen, <PageFile>[
      _text(
        '$taken.json',
        '{"maxDistance": 12, "components": [], "actions": {}}',
      ),
      _text(
        'pulse.json',
        '{"schemaVersion": 1, "revision": 7, "mode": "ascend_descend", '
            '"frameIntervalMs": 100, "frames": ["a", "b"]}',
      ),
    ]);
    screen
      ..expectText('Menu, id $taken-02, up to 12 blocks away')
      ..expectText('Animation, 2 frames, Ping-pong, revision 7');
  });

  test('a document of the open kind can take its place, in one step', () async {
    final ScreenDriver screen = await _local();
    final Workspace workspace = screen.session.open!.workspace;
    final WorkspaceDoc menu = workspace.active!;
    final String before = menu.json;
    Object? file() => jsonDecode(screen.session.open!.store.codeText);
    final Map<String, Object?> changed = <String, Object?>{
      ...jsonDecode(before) as Map<String, Object?>,
      'maxDistance': 7,
    };
    await _import(screen, <PageFile>[_text('shop.json', jsonEncode(changed))]);
    await screen.press('shop.json: Add');
    await screen.press('Replace ${menu.title}');
    await screen.press('Import 1 file');
    expect(workspace.docs, hasLength(1));
    expect(file(), containsPair('maxDistance', 7));
    expect(workspace.active!.id, menu.id);
    await screen.key('z', mod: true);
    expect(file(), jsonDecode(before));
  });

  test('a kind that exists once is replaced, never added', () async {
    final ScreenDriver screen = await _local(
      kinds: const <WorkspaceDocKind>[
        WorkspaceDocKind.menu,
        WorkspaceDocKind.motd,
      ],
    );
    await _import(screen, <PageFile>[
      _text('motd.json', fixtureText(WorkspaceDocKind.motd)),
    ]);
    await screen.press('motd.json: Replace motd');
    expect(screen.menuItems, <String>['Replace motd', 'Skip']);
  });

  test('pasted text is read as it is typed', () async {
    final ScreenDriver screen = await _local();
    final Workspace workspace = screen.session.open!.workspace;
    await screen.press('Import');
    expect(screen.enabled('Import'), isFalse);
    await screen.type('Paste JSON', '{"components": [');
    screen.expectText('That is not valid JSON.');
    await screen.type('Paste JSON', fixtureText(WorkspaceDocKind.scoreboard));
    screen.expectText('Pasted text');
    await screen.press('Import 1 file');
    expect(workspace.docs, hasLength(2));
    expect(workspace.active!.kind, WorkspaceDocKind.scoreboard);
  });

  test('a file can be left out', () async {
    final ScreenDriver screen = await _local();
    await _import(screen, <PageFile>[
      _text('spawn.json', fixtureText(WorkspaceDocKind.hologram)),
    ]);
    await screen.press('spawn.json: Add');
    await screen.press('Skip');
    expect(screen.enabled('Import'), isFalse);
  });

  test('a picture is known by its type, whatever its name ends in', () async {
    final ScreenDriver screen = await _local();
    await _import(screen, <PageFile>[
      PageFile.memory('logo.xbm', onePixel, mimeType: 'image/x-xbitmap'),
      PageFile.memory('mark.svg', onePixel),
      PageFile.memory('scan.tiff', utf8.encode('II*')),
    ]);
    expect(screen.shows('Image 1 x 1'), isTrue);
    expect(screen.shows('That is not valid JSON.'), isFalse);
    expect(screen.shows('The browser could not read this file.'), isTrue);
    await screen.press('Import 2 files');
    expect(screen.session.open!.images.images, hasLength(2));
  });

  test('a file dropped on the open dialog joins the list', () async {
    final ScreenDriver screen = await _local();
    await _import(screen, <PageFile>[
      _text('spawn.json', fixtureText(WorkspaceDocKind.hologram)),
    ]);
    await _import(screen, <PageFile>[
      _text('board.json', fixtureText(WorkspaceDocKind.scoreboard)),
    ]);
    expect(screen.page.widgets<ImportDialog>(), hasLength(1));
    await screen.press('Import 2 files');
    expect(screen.session.open!.workspace.docs, hasLength(3));
  });

  test('a document only Advanced lists says so in Simple', () async {
    final ScreenDriver screen = await _local(mode: EditorMode.simple);
    await _import(screen, <PageFile>[
      _text('words.json', fixtureText(WorkspaceDocKind.strings)),
    ]);
    await screen.press('Import 1 file');
    expect(screen.session.open!.workspace.docs, hasLength(2));
    await screen.press('Switch to Advanced');
    expect(screen.session.advanced, isTrue);
    expect(
      screen.session.open!.workspace.active!.kind,
      WorkspaceDocKind.strings,
    );
  });

  group('a whole workspace', () {
    test('adds its documents beside the others', () async {
      final String bundle = await _bundle(const <WorkspaceDocKind>[
        WorkspaceDocKind.menu,
        WorkspaceDocKind.scoreboard,
      ]);
      final ScreenDriver screen = await _local(
        kinds: const <WorkspaceDocKind>[
          WorkspaceDocKind.menu,
          WorkspaceDocKind.hologram,
        ],
      );
      final Workspace workspace = screen.session.open!.workspace;
      await _import(screen, <PageFile>[_text('backup.json', bundle)]);
      await screen.press('Import 1 file');
      // The menu is there already, word for word.
      expect(workspace.docs, hasLength(3));
      await screen.press('Undo');
      expect(workspace.docs, hasLength(2));
    });

    test('takes the place of the old one after a question', () async {
      final String bundle = await _bundle(const <WorkspaceDocKind>[
        WorkspaceDocKind.scoreboard,
      ]);
      final ScreenDriver screen = await _local();
      final EditorSession session = screen.session;
      await _import(screen, <PageFile>[_text('backup.json', bundle)]);
      await screen.press('backup.json: Add its documents');
      await screen.press('Replace this workspace');
      await screen.press('Import 1 file');
      expect(session.ui.questions.current, isNotNull);
      expect(screen.focusedName, 'Cancel');
      await screen.press('Cancel');
      expect(session.open!.workspace.docs.single.kind, WorkspaceDocKind.menu);
      await screen.press('Import 1 file');
      await screen.press('Replace');
      await screen.until(
        () =>
            session.open!.workspace.docs.single.kind ==
            WorkspaceDocKind.scoreboard,
      );
      expect(screen.control('Undo') == null || !screen.enabled('Undo'), isTrue);
    });

    test('never replaces the copy of a server', () async {
      final String bundle = await _bundle(const <WorkspaceDocKind>[
        WorkspaceDocKind.scoreboard,
      ]);
      final ScreenDriver screen = await MemoryServer().open();
      await _import(screen, <PageFile>[_text('backup.json', bundle)]);
      await screen.press('backup.json: Add its documents');
      expect(screen.menuItems, <String>['Add its documents', 'Skip']);
    });
  });
}
