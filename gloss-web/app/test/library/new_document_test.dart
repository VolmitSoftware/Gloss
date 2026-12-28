/// The New document dialog: choosing a kind and a start with the pointer and
/// with the keys.
library;

import 'package:arcane_ui_test/arcane_ui_test.dart' show PageFind;
import 'package:gloss_editor/doctype/doctype.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/session/editor_ui.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/screen_driver.dart';

void main() {
  Future<ScreenDriver> open({
    double width = 1440,
    EditorMode mode = EditorMode.advanced,
  }) async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: await fixtureHost(
        kinds: const <WorkspaceDocKind>[
          WorkspaceDocKind.menu,
          WorkspaceDocKind.tablist,
        ],
      ),
      width: width,
      mode: mode,
    );
    screen.page.run(screen.session.dialogs.newDocument);
    await screen.settle();
    return screen;
  }

  WorkspaceDoc active(ScreenDriver screen) =>
      screen.session.open!.workspace.active!;

  int count(ScreenDriver screen) => screen.session.open!.workspace.docs.length;

  test('a new file is called the same in every language', () async {
    final MemoryHost host = await fixtureHost(
      kinds: const <WorkspaceDocKind>[WorkspaceDocKind.hologram],
    );
    host.storage.setItem('gloss.locale', 'de_DE');
    final ScreenDriver screen = await ScreenDriver.open(host: host);
    final EditorStore store = screen.session.open!.store;
    for (final (WorkspaceDocKind kind, String id)
        in const <(WorkspaceDocKind, String)>[
          (WorkspaceDocKind.menu, 'new-menu'),
          (WorkspaceDocKind.containerPreview, 'new-preview'),
        ]) {
      screen.page.run(() => DocumentTypeRegistry.of(kind).createNew(store));
      await screen.settle();
      expect(active(screen).runtimeId, id);
      expect(active(screen).title, isNot(startsWith('New')));
    }
  });

  for (final double width in const <double>[1440, 390]) {
    group('at $width', () {
      test('a kind and Blank make a document that asks for its name', () async {
        final ScreenDriver screen = await open(width: width);
        await screen.press('Hologram');
        await screen.press('Blank');
        expect(active(screen).kind, WorkspaceDocKind.hologram);
        expect(count(screen), 3);
        expect(screen.session.ui.dialogs, isEmpty);
        await screen.type('Name', 'Spawn sign');
        await screen.key('Enter');
        expect(active(screen).title, 'Spawn sign');
      });

      test('a template fills the document', () async {
        final ScreenDriver screen = await open(width: width);
        await screen.press('Menu');
        await screen.press('Everything showcase');
        expect(active(screen).kind, WorkspaceDocKind.menu);
        expect(active(screen).json.length, greaterThan(1000));
      });

      test('the search finds a kind by its words', () async {
        final ScreenDriver screen = await open(width: width);
        await screen.type('Search kinds', 'sidebar');
        expect(screen.control('Scoreboard'), isNotNull);
        expect(screen.control('Hologram'), isNull);
        await screen.key('Enter');
        // It is what Blank would make.
        expect(screen.control('Blank'), isNull);
        await screen.press('Default board');
        expect(active(screen).kind, WorkspaceDocKind.scoreboard);
      });
    });
  }

  test('a start says what it is for', () async {
    final ScreenDriver screen = await open();
    await screen.press('Real drops');
    await screen.focus('Palmer House drift');
    expect(
      screen.page.role('note').all.map((PageFind tip) => tip.name),
      contains(
        'Slow, upright and legible: loot you are meant to read from across the '
        'room.',
      ),
    );
    await screen.press('Palmer House drift');
    expect(active(screen).kind, WorkspaceDocKind.realDrops);
  });

  test('a phone goes back from the starts to the kinds', () async {
    final ScreenDriver screen = await open(width: 390);
    await screen.press('Hologram');
    expect(screen.control('Marker'), isNull);
    await screen.press('Kinds');
    expect(screen.control('Marker'), isNotNull);
  });

  test('the one document of a kind is opened or replaced', () async {
    final ScreenDriver screen = await open();
    final String id = fixtureId(
      screen.session.open!.workspace,
      WorkspaceDocKind.tablist,
    );
    final String before = screen.session.open!.workspace.byId(id)!.json;
    await screen.press('Tab list Exists');
    screen.expectText('Replace with');
    await screen.press('Default tablist');
    expect(active(screen).id, id);
    expect(count(screen), 2);
    screen.page.run(screen.session.open!.store.flushAutosave);
    expect(active(screen).json, isNot(before));
    screen.expectText('Replaced Tab list');
    await screen.press('Undo');
    screen.page.run(screen.session.open!.store.flushAutosave);
    expect(active(screen).json, before);
  });

  test('Open leads to the one document of a kind', () async {
    final ScreenDriver screen = await open();
    await screen.press('Tab list Exists');
    await screen.press('Open tablist');
    expect(active(screen).title, 'tablist');
    expect(screen.session.ui.dialogs, isEmpty);
  });

  test('a seed makes the same document twice', () async {
    final ScreenDriver screen = await open();
    Future<String> random() async {
      await screen.press('Hologram');
      await screen.edit('Seed', '48151623');
      await screen.press('Random');
      screen.page.run(screen.session.open!.store.flushAutosave);
      return active(screen).json;
    }

    final String first = await random();
    screen.page.run(screen.session.dialogs.newDocument);
    await screen.settle();
    expect(await random(), first);
  });

  test('Simple has no seed and counts the kinds it leaves out', () async {
    final ScreenDriver screen = await open(mode: EditorMode.simple);
    await screen.press('Hologram');
    expect(screen.control('Seed'), isNull);
    expect(screen.control('Flow map'), isNull);
    await screen.press('7 kinds in Advanced');
    expect(screen.control('Flow map'), isNotNull);
  });

  test('New document here puts it into the folder', () async {
    final ScreenDriver screen = await open();
    late String folder;
    screen.page.run(() {
      screen.session.ui.closeAll();
      folder = screen.session.open!.workspace.createFolder(title: 'Shops').id;
      screen.session.dialogs.newDocument(folderId: folder);
    });
    await screen.settle();
    screen.expectText('In Shops');
    await screen.press('Hologram');
    await screen.press('Blank');
    expect(active(screen).folderId, folder);
    expect(screen.session.ui.side, SideTab.library);
  });
}
