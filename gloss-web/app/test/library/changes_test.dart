/// Changes: what Publish writes and deletes, a choice with both answers, and
/// the question before a publish that deletes much.
library;

import 'dart:async';
import 'dart:convert';

import 'package:gloss_editor/library/changes_view.dart';
import 'package:gloss_editor/services/editor_sync_controller.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/session/editor_ui.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../../tool/fake_server/kinds.dart';
import '../support/memory_server.dart';
import '../support/repositories.dart';
import '../support/screen_driver.dart';

WorkspaceDoc _menu(ScreenDriver screen) => screen.session.open!.workspace.docs
    .firstWhere((WorkspaceDoc doc) => doc.kind == WorkspaceDocKind.menu);

int _count(ScreenDriver screen) => screen.session.attention.publish!.count;

/// Changes the first menu here and shows Changes.
Future<WorkspaceDoc> _changeHere(ScreenDriver screen) async {
  final WorkspaceDoc menu = _menu(screen);
  screen.session.documents.open(menu.id);
  await screen.settle();
  await screen.edit('Offset X', '1');
  await screen.until(() => _count(screen) == 1);
  screen.session.ui.showTab(SideTab.changes);
  await screen.settle();
  return menu;
}

Future<WorkspaceDoc> _changeOnBothSides(
  MemoryServer server,
  ScreenDriver screen,
) async {
  final WorkspaceDoc menu = await _changeHere(screen);
  server.edit('menu', menu.runtimeId!, <String, Object?>{
    ...jsonDecode(menu.json) as Map<String, Object?>,
    'maxDistance': 12,
  });
  await screen.until(() => screen.shows('Needs a choice'));
  return menu;
}

void main() {
  test('a change is listed, and the server copy can come back', () async {
    final MemoryServer server = MemoryServer();
    final ScreenDriver screen = await server.open();
    screen.session.ui.showTab(SideTab.changes);
    await screen.settle();
    screen.expectText('No changes to publish');
    final WorkspaceDoc menu = await _changeHere(screen);
    screen.expectText('Publish writes');
    expect(screen.shows('Publish deletes'), isFalse);

    screen.session.documents.open(
      screen.session.open!.workspace.docs
          .firstWhere((WorkspaceDoc doc) => doc.id != menu.id)
          .id,
    );
    await screen.settle();
    await screen.press(menu.title);
    expect(screen.session.open!.workspace.activeId, menu.id);

    await screen.press('More, ${menu.title}');
    await screen.press('Use server copy');
    await screen.until(() => _count(screen) == 0);
    await screen.press('Undo');
    await screen.until(() => _count(screen) == 1);
  });

  test('Undo of the server copy goes with the next edit', () async {
    final ScreenDriver screen = await MemoryServer().open();
    final WorkspaceDoc menu = await _changeHere(screen);
    await screen.press(menu.title);
    await screen.press('More, ${menu.title}');
    await screen.press('Use server copy');
    await screen.until(() => _count(screen) == 0);
    expect(screen.control('Undo'), isNotNull);
    await screen.edit('Offset Y', '2');
    expect(screen.shows('${menu.title} is the server copy now'), isFalse);
    expect(screen.session.open!.store.canUndo, isTrue);
    await screen.until(() => _count(screen) == 1);
  });

  test('a document that the server lost has no copy to use', () async {
    final MemoryServer server = MemoryServer();
    final ScreenDriver screen = await server.open();
    final WorkspaceDoc menu = await _changeHere(screen);
    server.api.serverEdit(
      kindNamed('menu')!,
      menu.runtimeId!,
      null,
      'server',
      quiet: true,
    );
    await screen.press(menu.title);
    await screen.press('More, ${menu.title}');
    await screen.press('Use server copy');
    await screen.until(() => screen.shows('That is no longer on the server.'));
    expect(screen.shows('${menu.title} is the server copy now'), isFalse);
    expect(screen.session.open!.workspace.byId(menu.id), isNotNull);
    screen.expectText('Needs a choice');
  });

  test('what the server just sent is no change while it is stored', () async {
    final MemoryServer server = MemoryServer();
    final SlowWorkspaceRepository store = SlowWorkspaceRepository();
    final ScreenDriver screen = await server.open(
      host: server.host(workspaces: () => store),
    );
    final EditorSession session = screen.session;
    session.ui.showTab(SideTab.changes);
    await screen.until(() => screen.shows('No changes to publish'));
    final WorkspaceDoc menu = _menu(screen);
    final int before = session.open!.workspace.docs.length;
    store.wait = Completer<void>();
    final Map<String, Object?> sent = <String, Object?>{
      ...jsonDecode(menu.json) as Map<String, Object?>,
      'maxDistance': 12,
    };
    server.edit('menu', menu.runtimeId!, sent);
    await screen.until(() => menu.json.contains('"maxDistance": 12'));
    for (int round = 0; round < 5; round++) {
      await screen.settle();
      expect(session.open!.sync!.changes, isEmpty);
      expect(session.open!.sync!.stateOf(menu.id), isNull);
      screen.expectText('No changes to publish');
    }
    store.wait!.complete();

    store.wait = Completer<void>();
    server.edit('menu', 'one-more', sent);
    await screen.until(() => session.open!.workspace.docs.length > before);
    for (int round = 0; round < 5; round++) {
      await screen.settle();
      expect(session.open!.sync!.changes, isEmpty);
      screen.expectText('No changes to publish');
    }
    store.wait!.complete();
    store.wait = null;

    // Afterwards an edit counts again.
    session.documents.open(menu.id);
    await screen.settle();
    await screen.edit('Offset X', '1');
    await screen.until(() => _count(screen) == 1);
  });

  test('new and deleted documents stand in their groups', () async {
    final ScreenDriver screen = await MemoryServer().open();
    final EditorSession session = screen.session;
    final WorkspaceDoc menu = _menu(screen);
    session.documents
      ..duplicate(menu.id)
      ..delete(menu.id);
    session.ui.showTab(SideTab.changes);
    await screen.until(() => _count(screen) == 2);
    screen
      ..expectText('Publish writes')
      ..expectText('Publish deletes');
    expect(screen.page.outline, contains('img "New"'));
    expect(screen.page.outline, contains('img "Deleted"'));
    await screen.press('Publish deletes');
    expect(screen.control(menu.title), isNull, reason: 'The group is folded.');
    await screen.press('Publish deletes');
    await screen.press('Publish, 2');
    await screen.until(() => _count(screen) == 0);
    screen.expectText('No changes to publish');
  });

  group('a choice', () {
    test('Keep mine sends it with the next publish', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open();
      final WorkspaceDoc menu = await _changeOnBothSides(server, screen);
      expect(screen.page.widgets<ChangesView>(), hasLength(1));
      await screen.press('Keep mine, ${menu.title}');
      await screen.until(() => !screen.shows('Needs a choice'));
      expect(_count(screen), 1);
      screen.expectText('Publish writes');
    });

    test('Use server copy takes theirs, and Undo asks again', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open();
      final WorkspaceDoc menu = await _changeOnBothSides(server, screen);
      await screen.press('Use server copy, ${menu.title}');
      await screen.until(() => !screen.shows('Needs a choice'));
      expect(
        jsonDecode(screen.session.open!.workspace.byId(menu.id)!.json),
        containsPair('maxDistance', 12),
      );
      await screen.press('Undo');
      await screen.until(() => screen.shows('Needs a choice'));
    });
  });

  test('a later visit without the server still knows the changes', () async {
    final MemoryServer server = MemoryServer();
    final ScreenDriver first = await server.open();
    final WorkspaceDoc menu = await _changeHere(first);
    final String id = first.session.open!.serverId!;
    await first.until(() => first.shows('Saved'));
    server.trouble = 'unreachable';
    first.page.dispose();

    final ScreenDriver screen = await ScreenDriver.open(
      host: first.host,
      address: '#/server/$id',
    );
    screen.session.ui.showTab(SideTab.changes);
    await screen.until(() => screen.shows('Publish writes'));
    expect(
      screen.control('More, ${menu.title}'),
      isNull,
      reason: 'The server copy cannot be read.',
    );
    screen.session.forgetServer(id);
    await screen.settle();
    screen.expectText('Forgot Twin Peaks and 1 unpublished change');
  });

  test('a publish that deletes much asks, and can show them', () async {
    final MemoryServer server = MemoryServer();
    final ScreenDriver screen = await server.open();
    final EditorSession session = screen.session;
    for (int i = 0; i < 20; i++) {
      server.edit('menu', 'more-$i', jsonDecode(_menu(screen).json));
    }
    await screen.until(() => session.open!.workspace.docs.length >= 30);
    final List<WorkspaceDoc> all = session.open!.workspace.docs.toList();
    for (final WorkspaceDoc doc in all) {
      session.documents.delete(doc.id);
    }
    final int deletes = all.length;
    await screen.until(() => _count(screen) == deletes);
    await screen.press('Publish, $deletes');
    await screen.until(() => session.ui.questions.current != null);
    expect(screen.focusedName, 'Cancel', reason: 'The harmless one.');
    await screen.press('Show them');
    expect(session.ui.questions.current, isNull);
    expect(screen.page.widgets<ChangesView>(), hasLength(1));
    expect(_count(screen), deletes, reason: 'Nothing was sent.');
    screen.expectText('Publish deletes');

    await screen.press('Publish, $deletes');
    await screen.until(() => session.ui.questions.current != null);
    await screen.press('Delete $deletes');
    await screen.until(() => _count(screen) == 0);
  });
}
