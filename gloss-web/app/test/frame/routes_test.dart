/// Every address of the editor opens the place it names, and Back returns.
library;

import 'dart:async';

import 'package:arcane_ui_test/arcane_ui_test.dart';
import 'package:gloss_editor/app.dart';
import 'package:gloss_editor/dialogs/dialogs.dart';
import 'package:gloss_editor/frame/side_column.dart';
import 'package:gloss_editor/server/pair_page.dart';
import 'package:gloss_editor/server/start_page.dart';
import 'package:gloss_editor/services/storage_service.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/state/workspace_repository.dart';
import 'package:gloss_editor/state/workspace_route.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/import_link.dart';
import '../support/memory_host.dart';
import '../support/memory_server.dart';
import '../support/screen_driver.dart';

/// A storage that answers a reading once [answer] is done.
final class _SlowStore implements WorkspaceRepository {
  Completer<void>? answer;

  @override
  Future<String?> read(String key) async {
    await answer?.future;
    return StorageService.read(key);
  }

  @override
  bool write(String key, String value) => StorageService.write(key, value);
}

void main() {
  String address(ScreenDriver screen) =>
      '#${screen.host.routes.location}'.replaceFirst('##', '#');

  Future<ScreenDriver> two() async => ScreenDriver.open(
    host: await fixtureHost(
      kinds: const <WorkspaceDocKind>[
        WorkspaceDocKind.menu,
        WorkspaceDocKind.scoreboard,
      ],
    ),
  );

  test('#/ is the start page', () async {
    final ScreenDriver screen = await ScreenDriver.open(address: '#/');
    expect(screen.page.widgets<StartPage>(), hasLength(1));
    expect(address(screen), '#/');
  });

  test('#/workspace names its open document without a new step', () async {
    final ScreenDriver screen = await two();
    final Workspace workspace = screen.session.open!.workspace;
    expect(
      address(screen),
      '#/workspace/${workspace.id}/document/${workspace.activeId}',
    );
    expect(screen.host.routes.canPop, isFalse);
  });

  test('each document has an address, and Back goes to the last', () async {
    final ScreenDriver screen = await two();
    final Workspace workspace = screen.session.open!.workspace;
    final String menu = fixtureId(workspace, WorkspaceDocKind.menu);
    final String board = fixtureId(workspace, WorkspaceDocKind.scoreboard);
    expect(workspace.activeId, menu);

    screen.session.documents.open(board);
    await screen.settle();
    expect(address(screen), endsWith('/document/$board'));
    screen.host.routes.back();
    await screen.settle();
    expect(workspace.activeId, menu);
    screen.session.documents.open(board);
    await screen.settle();

    screen.session.go('#/');
    await screen.settle();
    expect(screen.page.widgets<StartPage>(), hasLength(1));
    screen.host.routes.back();
    await screen.until(() => screen.session.place == Place.editor);
    expect(screen.session.open!.workspace.activeId, board);
  });

  test('a link to a document opens it at the start', () async {
    final MemoryHost host = await fixtureHost(
      kinds: const <WorkspaceDocKind>[
        WorkspaceDocKind.menu,
        WorkspaceDocKind.scoreboard,
      ],
    );
    final Workspace workspace = await Workspace.open(
      repository: host.openWorkspaces(),
    );
    final String board = fixtureId(workspace, WorkspaceDocKind.scoreboard);
    final String link = '#/workspace/${workspace.id}/document/$board';
    workspace.dispose();
    final ScreenDriver screen = await ScreenDriver.open(
      host: host,
      address: link,
    );
    expect(screen.session.open!.workspace.activeId, board);
  });

  test('the code of a pairing link leaves the address at once', () async {
    final MemoryServer server = MemoryServer();
    final ScreenDriver screen = await ScreenDriver.open(
      host: server.host(),
      address: '#/pair/${server.code()}',
    );
    expect(screen.page.widgets<PairPage>(), hasLength(1));
    expect(address(screen), '#/pair');
    expect(screen.session.pairCode, isNotEmpty);
    screen.session.leavePair();
    await screen.settle();
    expect(screen.session.pairCode, isEmpty);
    expect(screen.page.widgets<StartPage>(), hasLength(1));
  });

  test('a paired server has an address, and so do its documents', () async {
    final ScreenDriver screen = await MemoryServer().open();
    final Workspace workspace = screen.session.open!.workspace;
    final String id = screen.session.open!.serverId!;
    expect(address(screen), '#/server/$id/document/${workspace.activeId}');
    final String other = workspace.docs.last.id;
    screen.session.go('#/server/$id/document/$other');
    await screen.settle();
    expect(workspace.activeId, other);

    screen.session.go('#/workspace');
    await screen.until(() => screen.session.open?.isServer == false);
    screen.host.routes.back();
    await screen.until(() => screen.session.open?.isServer == true);
  });

  test('an address has its own frame from the first moment', () async {
    for (final (String path, bool works) in const <(String, bool)>[
      ('/workspace', true),
      ('/', false),
    ]) {
      final MemoryHost host = MemoryHost(
        workspaces: () => _SlowStore()..answer = Completer<void>(),
      );
      host.routes.write(Uri.parse(path), replace: true);
      final PageDriver page = PageDriver(EditorApp(host), history: host.routes);
      addTearDown(page.dispose);
      page.pump();
      expect(
        page.widgets<SideColumn>(),
        hasLength(works ? 1 : 0),
        reason: path,
      );
    }
  });

  test('leaving while a workspace is read stays left', () async {
    final _SlowStore stored = _SlowStore();
    final ScreenDriver screen = await ScreenDriver.open(
      host: MemoryHost(workspaces: () => stored),
    );
    stored.answer = Completer<void>();
    unawaited(screen.session.reload());
    await screen.settle();
    expect(screen.session.place, Place.opening);
    screen.session.go('#/');
    await screen.settle();
    expect(screen.page.widgets<StartPage>(), hasLength(1));
    stored.answer!.complete();
    stored.answer = null;
    await screen.wait(const Duration(seconds: 1));
    expect(screen.session.place, Place.start);
    expect(address(screen), '#/');

    screen.session.go('#/workspace');
    await screen.until(() => screen.session.place == Place.editor);
  });

  test('a menu that a server hands over opens Import', () async {
    final String hash = menuImportHash(
      WorkspaceMenuImportEnvelope(
        runtimeId: 'shop',
        json: fixtureText(WorkspaceDocKind.menu),
      ),
    );
    final ScreenDriver screen = await ScreenDriver.open(address: hash);
    await screen.until(() => screen.page.widgets<ImportDialog>().isNotEmpty);
    expect(screen.session.place, Place.editor);
  });

  test('a link that is none says so and opens the start page', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      address: '#/nowhere/at/all',
    );
    expect(screen.page.widgets<StartPage>(), hasLength(1));
    final String text = screen.session.linkProblem!;
    expect(screen.shows(text), isTrue);
    await screen.press('Close');
    expect(screen.shows(text), isFalse);
  });

  test('a link to a document that Simple hides says where it is', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: await fixtureHost(
        kinds: const <WorkspaceDocKind>[
          WorkspaceDocKind.menu,
          WorkspaceDocKind.panel,
        ],
      ),
    );
    final Workspace workspace = screen.session.open!.workspace;
    final String flow = fixtureId(workspace, WorkspaceDocKind.panel);
    screen.session.setMode(EditorMode.simple);
    await screen.settle();
    screen.session.go('#/workspace/${workspace.id}/document/$flow');
    await screen.settle();
    expect(workspace.active!.kind, WorkspaceDocKind.menu);
    screen.expectText('panel is in Advanced.');
    // Back would lead to a document that leaves by itself again.
    expect(screen.session.open!.previous, isNull);
    await screen.press('Switch to Advanced');
    expect(workspace.activeId, flow);
    screen.expectText('Back to menu');
  });

  test('a document that is gone leaves the workspace open', () async {
    final ScreenDriver screen = await two();
    final String id = screen.session.open!.workspace.id;
    screen.session.go(
      '#/workspace/$id/document/00000000-0000-4000-8000-000000000000',
    );
    await screen.settle();
    expect(screen.session.place, Place.editor);
    expect(screen.session.linkProblem, isNotNull);
  });
}
