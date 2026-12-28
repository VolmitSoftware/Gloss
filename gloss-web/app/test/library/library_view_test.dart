/// The Library as a person uses it: finding, opening, naming, moving and
/// deleting documents and folders.
library;

import 'package:gloss_editor/library/library_list.dart';
import 'package:gloss_editor/library/library_view.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/screen_driver.dart';

void main() {
  Future<ScreenDriver> open({
    List<WorkspaceDocKind> kinds = const <WorkspaceDocKind>[
      WorkspaceDocKind.menu,
      WorkspaceDocKind.hologram,
      WorkspaceDocKind.scoreboard,
      WorkspaceDocKind.tablist,
      WorkspaceDocKind.animation,
    ],
    double width = 1440,
    EditorMode mode = EditorMode.advanced,
    LibraryOrder order = LibraryOrder.kinds,
  }) async {
    final MemoryHost host = await fixtureHost(kinds: kinds);
    final ScreenDriver screen = await ScreenDriver.open(
      host: host,
      width: width,
      mode: mode,
    );
    screen.page.run(() => screen.session.open!.store.library = order);
    await screen.settle();
    if (width < 760) await screen.press('Show library');
    return screen;
  }

  Workspace workspace(ScreenDriver screen) => screen.session.open!.workspace;

  List<String> titles(ScreenDriver screen) => <String>[
    for (final WorkspaceDoc doc in workspace(screen).docs) doc.title,
  ];

  for (final double width in const <double>[1440, 390]) {
    group('at $width', () {
      test('a row opens its document', () async {
        final ScreenDriver screen = await open(width: width);
        await screen.press('hologram');
        expect(workspace(screen).active!.title, 'hologram');
        // On a phone the list lies over the document.
        expect(screen.session.ui.sideDrawer, isFalse);
      });

      test('the search leaves what matches, and Enter opens it', () async {
        final ScreenDriver screen = await open(width: width);
        await screen.type('Search library', 'board');
        expect(screen.control('scoreboard'), isNotNull);
        expect(screen.control('hologram'), isNull);
        await screen.key('Enter');
        expect(workspace(screen).active!.title, 'scoreboard');
      });

      test('a new name is one step and can be read everywhere', () async {
        final ScreenDriver screen = await open(width: width);
        final String id = fixtureId(
          workspace(screen),
          WorkspaceDocKind.hologram,
        );
        await screen.focus('hologram');
        await screen.key('F2');
        await screen.type('Name', 'Spawn sign');
        await screen.key('Enter');
        expect(workspace(screen).byId(id)!.title, 'Spawn sign');
        screen.expectText('Spawn sign');
      });

      test('Delete takes a document away and Undo brings it back', () async {
        final ScreenDriver screen = await open(width: width);
        await screen.focus('hologram');
        await screen.key('Delete');
        expect(titles(screen), isNot(contains('hologram')));
        await screen.press('Undo');
        expect(titles(screen), contains('hologram'));
      });
    });
  }

  test('nothing found says so and clears again', () async {
    final ScreenDriver screen = await open();
    await screen.type('Search library', 'zebra');
    screen.expectText('Nothing matches');
    await screen.press('Clear search');
    expect(screen.control('hologram'), isNotNull);
  });

  test('Escape empties the search', () async {
    final ScreenDriver screen = await open();
    await screen.type('Search library', 'zebra');
    await screen.key('Escape');
    expect(screen.control('hologram'), isNotNull);
  });

  test('a kind folds, and stays folded', () async {
    final ScreenDriver screen = await open();
    await screen.press('Holograms 1');
    expect(screen.control('hologram'), isNull);
    await screen.press('Contents');
    await screen.press('Library');
    expect(screen.control('hologram'), isNull);
  });

  test('opening a document elsewhere unfolds and marks its row', () async {
    final ScreenDriver screen = await open();
    await screen.press('Holograms 1');
    screen.page.run(
      () => screen.session.documents.open(
        fixtureId(workspace(screen), WorkspaceDocKind.hologram),
      ),
    );
    await screen.settle();
    expect(screen.control('hologram'), isNotNull);
  });

  test('Mod D copies the document of the row and goes to the copy', () async {
    final ScreenDriver screen = await open();
    await screen.placeList(12);
    await screen.focus('hologram');
    await screen.key('d', mod: true);
    expect(titles(screen), contains('hologram copy'));
    expect(screen.focusedName, 'hologram copy');
    await screen.key('Delete');
    expect(titles(screen), contains('hologram'));
    expect(titles(screen), isNot(contains('hologram copy')));
  });

  test('the keys of the page work on a row that shares a letter', () async {
    final ScreenDriver screen = await open(
      kinds: <WorkspaceDocKind>[
        WorkspaceDocKind.hologram,
        WorkspaceDocKind.emoji,
        WorkspaceDocKind.scoreboard,
      ],
    );
    await screen.focus('hologram');
    await screen.key('e');
    expect(screen.session.open!.store.view, EditorView.properties);
    await screen.focus('hologram');
    await screen.key('s');
    expect(screen.focusedName, startsWith('S'));
  });

  test('Simple counts what it leaves out and leads there', () async {
    final ScreenDriver screen = await open(mode: EditorMode.simple);
    expect(screen.control('animation'), isNull);
    await screen.press('1 in Advanced');
    expect(screen.session.advanced, isTrue);
    expect(screen.control('animation'), isNotNull);
  });

  test('Simple says once that everything is in Advanced', () async {
    final ScreenDriver screen = await open(
      mode: EditorMode.simple,
      kinds: <WorkspaceDocKind>[WorkspaceDocKind.animation],
    );
    screen.expectText('1 document is in Advanced.');
    expect(screen.page.outline, isNot(contains('animation is in Advanced.')));
    expect(screen.control('1 in Advanced'), isNull);
    await screen.type('Search library', 'anim');
    expect(screen.control('1 in Advanced'), isNotNull);
    await screen.press('Switch to Advanced');
    expect(workspace(screen).active?.title, 'animation');
  });

  test('a kind with one file on a server is a row by itself', () async {
    final ScreenDriver screen = await open();
    await screen.press('Tab list');
    expect(workspace(screen).active!.title, 'tablist');
    screen.page.run(
      () => screen.session.documents.rename(
        workspace(screen).activeId!,
        'Friday event',
      ),
    );
    await screen.settle();
    // Both places say both names, so one is found with the other.
    expect('Tab list'.allMatches(screen.page.outline).length, greaterThan(1));
    expect(screen.control('Rename Friday event'), isNotNull);
  });

  group('folders', () {
    Future<String> folder(ScreenDriver screen, String title) async {
      late String id;
      screen.page.run(
        () => id = workspace(screen).createFolder(title: title).id,
      );
      await screen.settle();
      return id;
    }

    test('a new one asks for its name at once', () async {
      final ScreenDriver screen = await open(order: LibraryOrder.folders);
      await screen.press('New folder');
      await screen.type('Name', 'Shops');
      await screen.key('Enter');
      expect(workspace(screen).folders.single.title, 'Shops');
    });

    test('a document is moved by its menu', () async {
      final ScreenDriver screen = await open(order: LibraryOrder.folders);
      final String shops = await folder(screen, 'Shops');
      final String id = fixtureId(workspace(screen), WorkspaceDocKind.hologram);
      screen.page.run(() => screen.session.dialogs.move(<String>[id]));
      await screen.settle();
      await screen.press('Shops');
      await screen.press('Move');
      expect(workspace(screen).byId(id)!.folderId, shops);
      await screen.press('Undo');
      expect(workspace(screen).byId(id)!.folderId, isNull);
    });

    test('deleting one keeps its documents, and Undo puts them back', () async {
      final ScreenDriver screen = await open(order: LibraryOrder.folders);
      final String shops = await folder(screen, 'Shops');
      final String id = fixtureId(workspace(screen), WorkspaceDocKind.hologram);
      screen.page.run(() => workspace(screen).moveDocument(id, shops));
      await screen.settle();
      await screen.focus('Shops 1');
      await screen.key('Delete');
      expect(workspace(screen).folders, isEmpty);
      expect(workspace(screen).byId(id)!.folderId, isNull);
      screen.expectText('Deleted folder Shops, 1 document moved up');
      await screen.press('Undo');
      expect(workspace(screen).byId(id)!.folderId, shops);
    });
  });

  test('a thousand documents draw only the rows in sight', () async {
    final MemoryHost host = await fixtureHost(
      kinds: const <WorkspaceDocKind>[],
    );
    final Workspace made = await Workspace.open(
      repository: host.openWorkspaces(),
    );
    for (int index = 0; index < 1000; index++) {
      made.create(
        title: 'Menu $index',
        json: '{}',
        kind: WorkspaceDocKind.menu,
      );
    }
    await made.writesSettled;
    made.dispose();
    final ScreenDriver screen = await ScreenDriver.open(host: host);
    screen.page.run(
      () => screen.session.ui.setGroup(
        LibraryLine.kindLine(WorkspaceDocKind.menu),
        true,
      ),
    );
    await screen.settle();
    expect(screen.page.widgets<LibraryView>(), hasLength(1));
    expect(
      screen.page.role('treeitem').all.length +
          screen.page.role('option').all.length,
      lessThan(80),
    );
  });
}
