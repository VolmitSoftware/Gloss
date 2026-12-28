/// Start and the page of a pairing link.
library;

import 'package:arcane_ui/arcane_ui.dart';
import 'package:gloss_editor/dialogs/dialogs.dart';
import 'package:gloss_editor/frame/document_header.dart';
import 'package:gloss_editor/frame/places.dart';
import 'package:gloss_editor/services/server/server_profiles.dart';
import 'package:gloss_editor/services/storage_service.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/stage/slots.dart';
import 'package:gloss_editor/stage/world_stage_view.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/world/page/world_picture.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/memory_server.dart';
import '../support/screen_driver.dart';

void main() {
  group('Start', () {
    test('a first visit leads to a new document', () async {
      final ScreenDriver screen = await ScreenDriver.open(address: '#/');
      expect(screen.session.place, Place.start);
      screen.expectText('Gloss Editor');
      expect(screen.shows('Continue'), isFalse);
      expect(screen.focusedName, 'New document');
      await screen.key('Enter');
      expect(screen.session.place, Place.editor);
      expect(screen.page.widgets<NewDocumentDialog>(), hasLength(1));
    });

    test('a first visit has the example set one press away', () async {
      final ScreenDriver screen = await ScreenDriver.open(address: '#/');
      await screen.press('Open the example set');
      await screen.until(() => screen.session.place == Place.editor);
      expect(screen.session.ui.inWorld, isTrue);
      expect(screen.session.open!.workspace.docs.length, greaterThan(30));
      screen.expectText('What you see');
      screen.session.go('#/');
      await screen.settle();
      expect(screen.control('Open the example set'), isNull);
    });

    test('the keys go to the World at once', () async {
      final SlotRegistry<Widget> slots = SlotRegistry<Widget>()
        ..register(
          worldSlot,
          (WorldPicture _) => const StyledBox(
            id: WorldStageView.keys,
            tabIndex: 0,
            children: <Widget>[],
          ),
        );
      final ScreenDriver screen = await ScreenDriver.open(
        address: '#/',
        slots: slots,
      );
      await screen.press('Open the example set');
      await screen.until(() => screen.session.ui.inWorld);
      final PageWindow window = screen.page.window;
      expect(window.holdsFocus(WorldStageView.keys), isTrue);

      // Somebody who writes or uses a control goes on with it.
      for (final String place in const <String>[
        Places.librarySearch,
        DocumentHeader.dockButton,
      ]) {
        screen.page
          ..run(() => window.focus(place))
          ..run(screen.page.widgets<WorldPicturePane>().single.play.run.join);
        await screen.settle();
        expect(window.holdsFocus(place), isTrue, reason: place);
      }
    });

    test('Import opens the browser workspace and its dialog', () async {
      final ScreenDriver screen = await ScreenDriver.open(address: '#/');
      await screen.press('Import');
      expect(screen.session.place, Place.editor);
      expect(screen.page.widgets<ImportDialog>(), hasLength(1));
    });

    test('goes on with the workspace of this browser', () async {
      final ScreenDriver screen = await ScreenDriver.open(
        address: '#/',
        host: await fixtureHost(
          kinds: const <WorkspaceDocKind>[
            WorkspaceDocKind.menu,
            WorkspaceDocKind.hologram,
          ],
        ),
      );
      expect(screen.focusedName, 'This browser, 2 documents');
      await screen.key('Enter');
      expect(screen.session.place, Place.editor);
      expect(screen.session.open!.workspace.docs, hasLength(2));
    });

    test('goes on with a server, and leads to its settings', () async {
      final MemoryServer server = MemoryServer();
      final MemoryHost host = server.host();
      final ScreenDriver first = await server.open(host: host);
      final String id = first.session.open!.serverId!;
      first.session.go('#/');
      await first.settle();
      await first.press('More, Twin Peaks');
      expect(first.control('Pair again'), isNull);
      await first.press('Settings');
      expect(first.page.widgets<SettingsDialog>().single.server, id);
      first.expectText('Forget server');
      await first.key('Escape');
      await first.press(
        first.page
            .link()
            .all
            .map((one) => one.name)
            .firstWhere((String name) => name.startsWith('Twin Peaks')),
      );
      await first.until(() => first.session.open?.serverId == id);
    });

    test('a server whose pairing ended can be paired again', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open();
      final String id = screen.session.open!.serverId!;
      server.api.tokens.revoke(screen.session.servers.token(id)!.tokenId);
      screen.session.go('#/');
      await screen.until(() => screen.shows('Pairing ended'));
      await screen.press('More, Twin Peaks');
      await screen.press('Pair again');
      expect('${screen.host.routes.location}', endsWith('/pair/$id'));
    });

    test('a server of the list can be forgotten there', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open();
      screen.session.go('#/');
      await screen.settle();
      await screen.press('More, Twin Peaks');
      await screen.press('Forget server');
      expect(screen.session.servers.servers, isEmpty);
      await screen.press('Undo');
      screen.expectText('Twin Peaks');
    });

    test('reads the saved servers again, or forgets them', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver first = await server.open();
      const String key = ServerProfileStore.profilesKey;
      final String healthy = first.host.storage.getItem(key)!;

      final MemoryStorage storage = MemoryStorage()..setItem(key, '{');
      final ScreenDriver screen = await ScreenDriver.open(
        address: '#/',
        host: server.host(storage: storage),
      );
      screen.expectText('Could not read the saved servers');
      await screen.press('Try again');
      screen.expectText('Could not read the saved servers');
      expect(screen.session.toasts.toasts, hasLength(1));

      await screen.press('Forget servers');
      expect(screen.shows('Forget servers'), isFalse);
      expect(storage.getItem(key), isNull);
      await screen.press('Undo');
      expect(storage.getItem(key), '{');

      storage.setItem(key, healthy);
      await screen.press('Try again');
      expect(screen.session.place, Place.start);
      expect(screen.shows('Could not read the saved servers'), isFalse);
      expect(screen.session.servers.servers.single.name, 'Twin Peaks');
      screen.expectText('Twin Peaks');
    });

    test('a page from disk cannot pair and says where it works', () async {
      final ScreenDriver screen = await ScreenDriver.open(
        address: '#/',
        host: MemoryHost(page: MemoryPage(origin: 'null', fromDisk: true)),
      );
      screen.expectText('Pairing needs the hosted editor.');
      expect(screen.control('Pairing link'), isNull);
    });
  });

  group('a pairing link', () {
    Future<ScreenDriver> at(MemoryServer server, String code) =>
        ScreenDriver.open(host: server.host(), address: '#/pair/$code');

    test('pasted on Start shows the server, and Pair opens it', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await ScreenDriver.open(
        host: server.host(),
        address: '#/',
      );
      await screen.type(
        'Pairing link',
        'https://editor.example/#/pair/${server.code()}',
      );
      expect(screen.session.place, Place.pair);
      screen
        ..expectText('Pair Twin Peaks')
        ..expectText('Works until ')
        ..expectText('Publish every kind and images')
        ..expectText('Remember this browser');
      expect(screen.shows('Folders'), isFalse);
      expect(
        '${screen.host.routes.location}',
        endsWith('/pair'),
        reason: 'The secret is in no history.',
      );
      expect(screen.focusedName, 'Pair');
      expect(screen.control('Browser name'), isNull);
      await screen.press('Details');
      screen
        ..expectText('Fingerprint')
        ..expectText('Direct');
      await screen.edit('Browser name', 'Desk');
      await screen.press('Pair');
      await screen.until(() => screen.session.open?.isServer ?? false);
      expect(screen.session.servers.servers.single.name, 'Twin Peaks');
      expect(server.api.tokens.tokens.single.client, 'Desk');
    });

    test('names the folders it is limited to', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await at(
        server,
        server.code(folders: const <String>['shop', 'lobby/new']),
      );
      screen
        ..expectText('Folders')
        ..expectText('shop')
        ..expectText('lobby/new');
    });

    test('without Remember it lasts for this tab', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await at(server, server.code());
      await screen.press('Remember this browser');
      await screen.press('Pair');
      await screen.until(() => screen.session.open?.isServer ?? false);
      final String id = screen.session.open!.serverId!;
      expect(screen.session.servers.token(id), isNotNull);
      final ScreenDriver next = await ScreenDriver.open(
        host: MemoryHost(storage: screen.host.storage, connect: server.connect),
        address: '#/',
      );
      expect(next.session.servers.token(id), isNull);
    });

    test('Cancel goes back without pairing', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await at(server, server.code());
      await screen.press('Cancel');
      expect(screen.session.place, Place.start);
      expect(screen.session.servers.servers, isEmpty);
    });

    test('that is none asks for another one', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await at(server, 'nonsense');
      screen
        ..expectText('This is not a pairing link.')
        ..expectText('/gloss editor pair');
      expect(screen.focusedName, 'Pairing link');
      await screen.type('Pairing link', server.code());
      screen.expectText('Pair Twin Peaks');
      expect(screen.control('Pairing link'), isNull);
      expect(screen.focusedName, 'Pair');
    });

    test('that is not there yet is asked for as on Start', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await ScreenDriver.open(
        host: server.host(),
        address: '#/pair',
      );
      screen.expectText('/gloss editor pair');
      expect(screen.focusedName, 'Pairing link');
      await screen.type('Pairing link', server.code());
      screen.expectText('Pair Twin Peaks');
      expect(screen.control('Pairing link'), isNull);
    });

    test('that has ended is told by the server', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await at(server, server.code(ended: true));
      expect(screen.focusedName, 'Pair');
      await screen.press('Pair');
      await screen.until(() => screen.focusedName == 'Pairing link');
      screen
        ..expectText('Pair Twin Peaks')
        ..expectText('This link expired.');
      expect(screen.session.servers.servers, isEmpty);
    });

    test('works where the clock of the browser runs ahead', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await at(server, server.code(passed: true));
      await screen.press('Pair');
      await screen.until(() => screen.session.open?.isServer ?? false);
    });

    test('that was used already asks for another one', () async {
      final MemoryServer server = MemoryServer();
      final String code = server.code();
      final ScreenDriver first = await at(server, code);
      await first.press('Pair');
      await first.until(() => first.session.open?.isServer ?? false);
      final ScreenDriver second = await at(server, code);
      await second.press('Pair');
      await second.until(() => second.focusedName == 'Pairing link');
      second.expectText('This link was already used.');
      expect(second.session.servers.servers, isEmpty);
    });

    test('of a server that does not answer can be tried again', () async {
      final MemoryServer server = MemoryServer()..trouble = 'unreachable';
      final ScreenDriver screen = await at(server, server.code());
      await screen.press('Pair');
      await screen.until(() => screen.focusedName == 'Pair');
      expect(screen.page.role('alert').exists, isTrue);
      screen.expectText('The browser blocked the connection to your server.');
      server.trouble = null;
      await screen.press('Pair');
      await screen.until(() => screen.session.open?.isServer ?? false);
    });
  });
}
