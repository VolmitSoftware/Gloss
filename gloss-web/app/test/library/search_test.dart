/// Search: documents, parts, settings and commands by the words of their
/// names.
library;

import 'package:gloss_editor/dialogs/dialogs.dart';
import 'package:gloss_editor/search/findings.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';

Finding _one(FindingGroup group, String label) =>
    Finding(group, label, () {}, detail: 'detail');

void main() {
  group('the index', () {
    test('every word has to appear, in any order', () {
      final SearchIndex index = SearchIndex(<Finding>[
        _one(FindingGroup.documents, 'Shop open'),
        _one(FindingGroup.documents, 'Shop closed'),
      ]);
      expect(index.find('open shop').rows.single.label, 'Shop open');
      expect(index.find('open shop door').rows, isEmpty);
    });

    test('a name that starts with the words comes first', () {
      final SearchIndex index = SearchIndex(<Finding>[
        _one(FindingGroup.documents, 'My lobby'),
        _one(FindingGroup.documents, 'Lobby'),
        _one(FindingGroup.commands, 'Lobby command'),
      ]);
      expect(index.find('lobby').rows.map((Finding one) => one.label), <String>[
        'Lobby',
        'My lobby',
        'Lobby command',
      ]);
    });

    test('many documents leave room for the other lists', () {
      final SearchIndex index = SearchIndex(<Finding>[
        for (int i = 0; i < 200; i++) _one(FindingGroup.documents, 'Shop $i'),
        for (int i = 0; i < 5; i++) _one(FindingGroup.commands, 'Shop do $i'),
      ]);
      final SearchResults found = index.find('shop');
      expect(found.rows, hasLength(SearchIndex.limit));
      expect(found.more, 145);
      expect(
        found.rows.where((Finding one) => one.group == FindingGroup.commands),
        hasLength(5),
      );
    });

    test('before anything is typed the commands are in sight', () {
      final SearchIndex index = SearchIndex(<Finding>[
        for (int i = 0; i < 200; i++) _one(FindingGroup.documents, 'Shop $i'),
        for (int i = 0; i < 5; i++) _one(FindingGroup.commands, 'Do $i'),
      ]);
      final SearchResults found = index.find(' ');
      expect(found.rows, hasLength(13));
      expect(found.more, 192);
    });
  });

  Future<ScreenDriver> open({EditorMode mode = EditorMode.advanced}) async =>
      ScreenDriver.open(
        host: await fixtureHost(
          kinds: const <WorkspaceDocKind>[
            WorkspaceDocKind.menu,
            WorkspaceDocKind.hologram,
            WorkspaceDocKind.scoreboard,
          ],
        ),
        mode: mode,
      );

  Future<void> find(ScreenDriver screen, String words) async {
    await screen.key('k', mod: true);
    await screen.type('Search', words);
  }

  test('a document opens by its name and by its kind', () async {
    final ScreenDriver screen = await open();
    final Workspace workspace = screen.session.open!.workspace;
    final WorkspaceDoc board = workspace.docs.firstWhere(
      (WorkspaceDoc doc) => doc.kind == WorkspaceDocKind.scoreboard,
    );
    screen.session.documents.rename(board.id, 'Arena scores');
    await find(screen, 'arena');
    await screen.key('Enter');
    expect(workspace.activeId, board.id);

    await find(screen, 'hologram');
    await screen.key('Enter');
    expect(workspace.active!.kind, WorkspaceDocKind.hologram);
  });

  test('a part opens in Properties', () async {
    final ScreenDriver screen = await open();
    final EditorSession session = screen.session;
    final String id = session.open!.store.menu.components.first.id;
    await find(screen, id);
    await screen.key('Enter');
    expect(session.openPart!.ref.key, id);
  });

  test('a setting of the open part is shown', () async {
    final ScreenDriver screen = await open();
    await find(screen, 'max distance');
    await screen.key('Enter');
    expect(screen.session.ui.reveal, isNotNull);
    expect(screen.shows('Max distance'), isTrue);
  });

  test('what cannot run now is not listed', () async {
    final ScreenDriver screen = await open();
    await find(screen, 'undo');
    expect(screen.control('Undo'), isNull);
  });

  test('a command may open a dialog', () async {
    final ScreenDriver screen = await open();
    await find(screen, 'keyboard');
    await screen.key('Enter');
    expect(screen.page.widgets<ShortcutsDialog>(), hasLength(1));
  });

  test('each type of component has a row of its own', () async {
    final ScreenDriver screen = await open();
    await find(screen, 'component new');
    final List<String> names = <String>[
      for (final Finding one in SearchIndex.of(
        screen.session,
      ).find('component new').rows)
        one.label,
    ];
    expect(names.length, greaterThan(5));
    expect(names.toSet(), hasLength(names.length));
  });
}
