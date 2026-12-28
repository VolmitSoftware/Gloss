/// Settings: the paired servers, forgetting one, and what this browser keeps.
library;

import 'package:gloss_editor/dialogs/dialogs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/services/catalogs.dart';
import 'package:gloss_editor/services/server/server_profiles.dart';
import 'package:gloss_editor/services/storage_service.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/memory_server.dart';
import '../support/screen_driver.dart';

void main() {
  group('Servers', () {
    test('without one it leads to pairing', () async {
      final ScreenDriver screen = await ScreenDriver.open();
      screen.session.dialogs.settings();
      await screen.settle();
      screen.expectText('No server is paired');
      await screen.press('Pair a server');
      expect(screen.page.widgets<PairDialog>(), hasLength(1));
      expect(screen.page.widgets<SettingsDialog>(), isEmpty);
    });

    test('shows the open one with what the pairing allows', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open();
      await screen.press('Servers: Online');
      screen
        ..expectText('Online')
        ..expectText('Path')
        ..expectText('Pairing ends')
        ..expectText('Allows')
        ..expectText('Fingerprint')
        ..expectText('Token');
      screen.session.setMode(EditorMode.simple);
      await screen.settle();
      expect(screen.shows('Fingerprint'), isFalse);
      expect(screen.shows('Path'), isFalse);
      expect(screen.shows('Token'), isFalse);
    });

    test('Disconnect and Reconnect', () async {
      final ScreenDriver screen = await MemoryServer().open();
      screen.session.dialogs.settings();
      await screen.settle();
      await screen.press('Disconnect');
      await screen.until(() => screen.control('Reconnect') != null);
      await screen.press('Reconnect');
      await screen.until(() => screen.control('Disconnect') != null);
    });

    test('Pair again asks for the same scopes and folders', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open(
        scopes: const <String>['read', 'publish:screens'],
        folders: const <String>['shop'],
      );
      final String id = screen.session.open!.serverId!;
      screen.session.dialogs.settings();
      await screen.settle();
      screen
        ..expectText('Publish menus and screens')
        ..expectText('Folders');
      await screen.press('Pair again');
      expect(screen.session.place, Place.pair);
      expect(screen.session.ui.covered, isFalse);
      screen
        ..expectText('Pair Twin Peaks')
        ..expectText(
          '/gloss editor pair scopes=read,publish:screens folders=shop',
        );
      final String before = server.api.tokens.tokens.single.id;
      await screen.type('Pairing link', server.code());
      await screen.press('Pair');
      await screen.until(() => screen.session.open?.serverId == id);
      expect(screen.session.servers.servers, hasLength(1));
      await screen.until(
        () => server.api.tokens.token(before) == null,
        orElse: 'The pairing that was replaced goes on.',
      );
      expect(server.api.tokens.tokens, hasLength(1));
    });

    test('Cancel after Pair again leads back to the server', () async {
      final ScreenDriver screen = await MemoryServer().open();
      final String id = screen.session.open!.serverId!;
      screen.session.dialogs.settings();
      await screen.settle();
      await screen.press('Pair again');
      await screen.press('Cancel');
      await screen.until(() => screen.session.place == Place.editor);
      expect(screen.session.open!.serverId, id);
    });

    Future<(MemoryServer, ScreenDriver)> forgotten({
      bool changed = false,
    }) async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open();
      final EditorSession session = screen.session;
      if (changed) {
        session.documents.delete(session.open!.workspace.docs.first.id);
        await screen.until(() => session.attention.publish!.count == 1);
      }
      session.dialogs.settings();
      await screen.settle();
      await screen.press('Forget server');
      expect(session.servers.servers, isEmpty);
      expect(session.place, Place.start);
      expect(session.ui.covered, isFalse);
      expect(server.asked('DELETE /v1/token'), 0);
      return (server, screen);
    }

    test('Forget server does it at once, and Undo takes it back', () async {
      final (MemoryServer server, ScreenDriver screen) = await forgotten(
        changed: true,
      );
      final EditorSession session = screen.session;
      screen.expectText('Forgot Twin Peaks and 1 unpublished change');
      await screen.press('Undo');
      await screen.until(() => session.open?.isServer ?? false);
      await screen.until(() => session.attention.publish?.count == 1);
      await screen.wait(const Duration(seconds: 10));
      expect(server.asked('DELETE /v1/token'), 0);
      expect(server.api.tokens.tokens, hasLength(1));
    });

    test('without Undo the pairing ends on the server too', () async {
      final (MemoryServer server, ScreenDriver screen) = await forgotten();
      screen.expectText('Forgot Twin Peaks');
      await screen.wait(const Duration(seconds: 10));
      await screen.until(() => server.api.tokens.tokens.isEmpty);
      expect(server.asked('DELETE /v1/token'), 1);
      expect(screen.shows('Undo'), isFalse);
    });

    test('and when the page closes before', () async {
      final (MemoryServer server, ScreenDriver screen) = await forgotten();
      screen.page.run(screen.host.close);
      await screen.until(() => server.api.tokens.tokens.isEmpty);
      expect(screen.session.servers.servers, isEmpty);
    });

    test('a server that does not answer hears it at the next visit', () async {
      final (MemoryServer server, ScreenDriver screen) = await forgotten();
      server.trouble = 'unreachable';
      screen.page.run(screen.host.close);
      await screen.settle();
      screen.page.dispose();
      expect(server.api.tokens.tokens, hasLength(1));
      server.trouble = null;
      final ScreenDriver next = await ScreenDriver.open(
        host: server.host(storage: screen.host.storage),
        address: '#/',
      );
      await next.until(() => server.api.tokens.tokens.isEmpty);
      expect(next.session.servers.servers, isEmpty);
    });

    test('another tab that forgot the server closes its workspace', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open();
      screen.page.run(
        () => screen.host.otherTab(ServerProfileStore.profilesKey, '[]'),
      );
      await screen.until(() => screen.session.place == Place.start);
      screen.expectText('Another tab forgot Twin Peaks');
      expect(server.asked('DELETE /v1/token'), 0);
    });
  });

  group('Storage', () {
    Future<ScreenDriver> storage(MemoryHost host) async {
      final ScreenDriver screen = await ScreenDriver.open(host: host);
      screen.session.dialogs.settings();
      await screen.settle();
      await screen.press('Storage');
      return screen;
    }

    test('counts what is here', () async {
      final ScreenDriver screen = await storage(
        await fixtureHost(
          kinds: const <WorkspaceDocKind>[
            WorkspaceDocKind.menu,
            WorkspaceDocKind.hologram,
          ],
        ),
      );
      screen
        ..expectText('Browser storage')
        ..expectText('Custom item catalog')
        ..expectText('None')
        ..expectText('2, ');
    });

    test('erasing asks, and takes servers and pairings too', () async {
      final MemoryServer server = MemoryServer();
      final MemoryHost host = server.host();
      final ScreenDriver screen = await server.open(host: host);
      final EditorSession session = screen.session;
      final String id = session.open!.serverId!;
      session.dialogs.settings(SettingsPage.storage);
      await screen.settle();
      await screen.press('Erase all local data');
      screen
        ..expectText('Erase everything?')
        ..expectText('1 server workspace and its pairing.');
      expect(screen.focusedName, 'Cancel');
      await screen.press('Cancel');
      expect(session.servers.servers, hasLength(1));

      await screen.press('Erase all local data');
      await screen.press('Erase');
      await screen.until(() => session.servers.servers.isEmpty);
      await screen.until(() => session.open?.isServer == false);
      expect(
        StorageService.keys().where((String key) => key.contains(id)),
        isEmpty,
      );
    });

    test('Export first leads to the whole workspace', () async {
      final ScreenDriver screen = await storage(
        await fixtureHost(
          kinds: const <WorkspaceDocKind>[WorkspaceDocKind.menu],
        ),
      );
      await screen.press('Erase all local data');
      await screen.press('Export first');
      await screen.until(() => screen.page.widgets<ExportDialog>().isNotEmpty);
      expect(screen.page.widgets<ExportDialog>().single.whole, isTrue);
      expect(screen.session.open!.workspace.docs, hasLength(1));
    });

    test('the custom item catalog can be forgotten and comes back', () async {
      final MemoryHost host = MemoryHost();
      host.storage.setItem(
        HuiCustomItemCatalog.storageKey,
        '{"items":[{"provider":"nexo","id":"gem"}]}',
      );
      final ScreenDriver screen = await storage(host);
      // The catalogs are read while the page is up already.
      await screen.until(() => screen.shows('1 item, nexo'));
      await screen.press('Forget');
      screen.expectText('None');
      expect(host.storage.getItem(HuiCustomItemCatalog.storageKey), isNull);
      await screen.press('Undo');
      screen.expectText('1 item, nexo');
      expect(host.storage.getItem(HuiCustomItemCatalog.storageKey), isNotNull);
    });
  });
}
