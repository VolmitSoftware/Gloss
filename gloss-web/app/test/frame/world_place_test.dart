/// The World is a place of its own: a row, an address, a way there and back.
library;

import 'dart:async';

import 'package:arcane_ui/workbench.dart' show WorkRow;
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/memory_server.dart';
import '../support/screen_driver.dart';

void main() {
  String address(ScreenDriver screen) =>
      '#${screen.host.routes.location}'.replaceFirst('##', '#');

  Future<ScreenDriver> two({EditorMode? mode = EditorMode.advanced}) async =>
      ScreenDriver.open(
        mode: mode,
        host: await fixtureHost(
          kinds: const <WorkspaceDocKind>[
            WorkspaceDocKind.hologram,
            WorkspaceDocKind.scoreboard,
          ],
        ),
      );

  test('the first row of the Library opens it, and Back returns', () async {
    final ScreenDriver screen = await two();
    final Workspace workspace = screen.session.open!.workspace;
    final WorkRow first = screen.page.widgets<WorkRow>().first;
    expect(first.name, 'World');
    expect(first.active, isFalse);
    first.onTap!();
    await screen.settle();
    expect(address(screen), '#/workspace/${workspace.id}/world');
    expect(screen.session.ui.inWorld, isTrue);
    expect(screen.page.widgets<WorkRow>().first.active, isTrue);
    expect(
      screen.page.widgets<WorkRow>().where((WorkRow row) => row.active),
      hasLength(1),
    );
    screen.host.routes.back();
    await screen.settle();
    expect(address(screen), endsWith('/document/${workspace.activeId}'));
    expect(screen.session.ui.inWorld, isFalse);
  });

  test('a link to it opens it at the start', () async {
    final MemoryHost host = await fixtureHost(
      kinds: const <WorkspaceDocKind>[WorkspaceDocKind.hologram],
    );
    final Workspace workspace = await Workspace.open(
      repository: host.openWorkspaces(),
    );
    final String link = '#/workspace/${workspace.id}/world';
    workspace.dispose();
    final ScreenDriver screen = await ScreenDriver.open(
      host: host,
      address: link,
    );
    expect(screen.session.ui.inWorld, isTrue);
    expect(address(screen), link);
    expect(screen.host.routes.canPop, isFalse);
    screen.expectText('What you see');
  });

  test('a paired server has one of its own', () async {
    final ScreenDriver screen = await MemoryServer().open();
    final String id = screen.session.open!.serverId!;
    screen.session.showWorld();
    await screen.settle();
    expect(address(screen), '#/server/$id/world');
    screen.host.routes.back();
    await screen.settle();
    expect(address(screen), contains('/document/'));
  });

  test('a document opened from there is one step', () async {
    final ScreenDriver screen = await two();
    final Workspace workspace = screen.session.open!.workspace;
    final String board = fixtureId(workspace, WorkspaceDocKind.scoreboard);
    screen.session.showWorld();
    await screen.settle();
    screen.session.documents.open(board);
    await screen.settle();
    expect(address(screen), endsWith('/document/$board'));
    screen.host.routes.back();
    await screen.settle();
    expect(address(screen), endsWith('/world'));
    expect(screen.session.ui.inWorld, isTrue);
  });

  test('a picked document has its settings in the dock', () async {
    final ScreenDriver screen = await two();
    final Workspace workspace = screen.session.open!.workspace;
    final String hologram = fixtureId(workspace, WorkspaceDocKind.hologram);
    screen.session.showWorld();
    await screen.settle();
    expect(screen.session.dockContent, DockContent.world);
    screen.session.pickInWorld(hologram);
    await screen.settle();
    expect(address(screen), endsWith('/world'));
    expect(screen.session.dockContent, DockContent.properties);
    expect(screen.session.commands.has('view.code'), isTrue);
    screen.session.pickInWorld(null);
    await screen.settle();
    expect(screen.session.dockContent, DockContent.world);
    // What is behind the World is not what a key means there.
    expect(screen.session.commands.has('view.code'), isFalse);
    expect(screen.session.commands.has('edit.rename'), isFalse);
  });

  test('a deleted document leaves it, and Undo brings it back', () async {
    final ScreenDriver screen = await two();
    final Workspace workspace = screen.session.open!.workspace;
    final String hologram = fixtureId(workspace, WorkspaceDocKind.hologram);
    screen.session
      ..showWorld()
      ..pickInWorld(hologram)
      ..documents.delete(hologram);
    await screen.settle();
    expect(screen.session.ui.inWorld, isTrue);
    expect(screen.session.ui.worldPick, isNull);
    await screen.press('Undo');
    expect(screen.session.ui.worldPick, hologram);
  });

  test('Simple shows there what only Advanced lists', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      mode: EditorMode.simple,
      host: await fixtureHost(
        kinds: const <WorkspaceDocKind>[
          WorkspaceDocKind.hologram,
          WorkspaceDocKind.nametag,
        ],
      ),
    );
    final Workspace workspace = screen.session.open!.workspace;
    final String nametag = fixtureId(workspace, WorkspaceDocKind.nametag);
    screen.session
      ..showWorld()
      ..pickInWorld(nametag);
    await screen.settle();
    expect(workspace.activeId, nametag);
    expect(screen.session.ui.worldPick, nametag);
  });

  test('reading the workspace again stays there', () async {
    final ScreenDriver screen = await two();
    screen.session.showWorld();
    await screen.settle();
    unawaited(screen.session.reload());
    await screen.until(() => screen.session.place == Place.editor);
    expect(screen.session.ui.inWorld, isTrue);
    expect(address(screen), endsWith('/world'));
  });

  test('a meadow with nothing in it offers the example set once', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: await fixtureHost(
        kinds: const <WorkspaceDocKind>[WorkspaceDocKind.menu],
      ),
    );
    screen.session.showWorld();
    await screen.settle();
    await screen.press('Open the example set');
    expect(OpenDocs(screen).count, greaterThan(30));
    await screen.until(() => screen.control('Open the example set') == null);
  });

  test('an empty workspace offers the example set', () async {
    final ScreenDriver screen = await two();
    final OpenDocs docs = OpenDocs(screen);
    screen.session.showWorld();
    docs.deleteAll();
    await screen.settle();
    screen.expectText('No documents yet');
    await screen.press('Open the example set');
    expect(docs.count, greaterThan(30));
    screen.expectText('What you see');
    await screen.press('Undo');
    expect(docs.count, 0);
  });
}

final class OpenDocs {
  const OpenDocs(this.screen);

  final ScreenDriver screen;
  EditorStore get _store => screen.session.open!.store;
  int get count => _store.workspace.docs.length;

  void deleteAll() {
    for (final WorkspaceDoc doc in _store.workspace.docs.toList()) {
      _store.deleteDocument(doc.id);
    }
  }
}
