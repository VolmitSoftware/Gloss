/// Every state that needs attention says so in the strip under the toolbar,
/// its action works, and the notice goes with its cause.
library;

import 'dart:async';
import 'dart:convert';

import 'package:gloss_editor/attention/attention.dart';
import 'package:gloss_editor/dialogs/dialogs.dart';
import 'package:gloss_editor/library/changes_view.dart';
import 'package:gloss_editor/logic/advanced_notice.dart';
import 'package:gloss_editor/server/pair_page.dart';
import 'package:gloss_editor/services/storage_service.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/session/editor_ui.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:gloss_editor/state/workspace_repository.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/memory_server.dart';
import '../support/screen_driver.dart';
import '../support/shared_store.dart';

void main() {
  Set<String> ids(ScreenDriver screen) => <String>{
    for (final Matter matter in screen.session.attention.matters) matter.id,
  };

  Future<ScreenDriver> local({
    MemoryHost? host,
    EditorMode mode = EditorMode.advanced,
  }) async => ScreenDriver.open(
    host: await fixtureHost(
      host: host,
      kinds: const <WorkspaceDocKind>[
        WorkspaceDocKind.hologram,
        WorkspaceDocKind.scoreboard,
      ],
    ),
    mode: mode,
  );

  group('in this browser', () {
    test('full storage, and Try again after room was made', () async {
      final MemoryStorage storage = MemoryStorage();
      final ScreenDriver screen = await local(
        host: MemoryHost(storage: storage),
      );
      storage.full = true;
      await screen.edit('View range', '20');
      await screen.key('s', mod: true);
      await screen.until(
        () => screen.shows(
          'Browser storage is full, so this change was not saved.',
        ),
      );
      expect(screen.shows('Not saved'), isTrue);
      expect(screen.control('Export'), isNotNull);

      storage.full = false;
      await screen.press('Try again');
      await screen.until(() => ids(screen).isEmpty);
      expect(screen.shows('Not saved'), isFalse);
    });

    test('another tab has the workspace', () async {
      final OtherTab other = OtherTab();
      final ScreenDriver screen = await local(host: MemoryHost(tabs: other));
      expect(
        screen.shows('Open in another tab. Here it can only be read.'),
        isTrue,
      );
      expect(screen.shows('Read only'), isTrue);
      expect(screen.enabled('View range'), isFalse);
      expect(screen.enabled('New document'), isFalse);
      await screen.press('Edit here');
      await screen.until(() => ids(screen).isEmpty);
      expect(screen.enabled('View range'), isTrue);
    });

    test('the other tab closes', () async {
      final OtherTab other = OtherTab();
      final ScreenDriver screen = await local(host: MemoryHost(tabs: other));
      expect(ids(screen), <String>{'other-tab'});
      other.letGo();
      await screen.until(() => ids(screen).isEmpty);
    });

    test('text of Code that the document has left behind', () async {
      final ScreenDriver screen = await local();
      final EditorStore store = screen.session.open!.store;
      final String id = screen.session.open!.workspace.activeId!;
      screen.session.open!.drafts.park(id, '{ "mine": 1', base: store.codeText);
      await screen.settle();
      expect(screen.shows('Text not applied'), isTrue);
      expect(ids(screen), isEmpty);
      await screen.edit('View range', '20');
      expect(
        screen.shows('hologram changed while its text was not applied.'),
        isTrue,
      );
      await screen.press('Keep mine');
      expect(ids(screen), isEmpty);
      expect(screen.shows('Text not applied'), isTrue);

      await screen.edit('View range', '24');
      await screen.press('Load it');
      expect(ids(screen), isEmpty);
      expect(screen.shows('Text not applied'), isFalse);
    });

    test('a saved workspace that cannot be read', () async {
      final MemoryHost host = await fixtureHost();
      for (final String key in host.storage.keys.toList()) {
        if (key.startsWith('gloss.workspace')) {
          host.storage.setItem(key, '{ broken');
        }
      }
      final ScreenDriver screen = await ScreenDriver.open(host: host);
      expect(ids(screen), contains('damaged'));
      expect(screen.control('Export'), isNotNull);
      await screen.press('Import');
      expect(screen.page.widgets<ImportDialog>(), hasLength(1));
    });

    test('another tab saved over this one', () async {
      final SharedStore stored = SharedStore();
      final ScreenDriver screen = await local(
        host: MemoryHost(workspaces: stored.openWorkspaces),
      );
      final Workspace other = await Workspace.open(
        repository: stored.openWorkspaces(),
      );
      other.create(
        title: 'theirs',
        json: fixtureText(WorkspaceDocKind.menu),
        kind: WorkspaceDocKind.menu,
      );
      await other.writesSettled;
      other.dispose();
      await screen.settle();
      expect(ids(screen), <String>{'moved-on'});
      expect(screen.enabled('View range'), isFalse);

      await screen.press('Reload');
      await screen.until(() => ids(screen).isEmpty);
      final Workspace workspace = screen.session.open!.workspace;
      expect(
        workspace.docs.map((WorkspaceDoc one) => one.title),
        contains('theirs'),
      );
      screen.session.documents.open(
        fixtureId(workspace, WorkspaceDocKind.hologram),
      );
      await screen.settle();
      await screen.edit('View range', '20');
      await screen.key('s', mod: true);
      await screen.until(() => !workspace.hasUnsavedChanges);
      expect(ids(screen), isEmpty);

      final Workspace read = await Workspace.open(
        repository: stored.openWorkspaces(),
      );
      expect(read.active!.json, contains('20'));
      read.dispose();
      expect(stored.open, hasLength(1));
    });

    test('storage is nearly full', () async {
      final MemoryStorage storage = MemoryStorage();
      storage.setItem('gloss.images.big', 'x' * (2250 * 1024));
      final ScreenDriver screen = await local(
        host: MemoryHost(storage: storage),
      );
      await screen.until(() => ids(screen).contains('storage'));
      await screen.press('Show images');
      expect(screen.page.widgets<ImagesDialog>(), hasLength(1));
      await screen.key('Escape');
      await screen.press('Close');
      expect(ids(screen), isEmpty);
    });

    test('the last change before a sudden exit came back', () async {
      final _Database stored = _Database();
      final MemoryStorage storage = MemoryStorage();
      MemoryHost host() =>
          MemoryHost(storage: storage, workspaces: () => stored);
      final ScreenDriver before = await local(host: host());
      stored.stuck = true;
      await before.edit('View range', '20');
      before.host.exit();

      stored.stuck = false;
      final ScreenDriver after = await ScreenDriver.open(host: host());
      expect(
        after.shows('The last change to hologram was brought back.'),
        isTrue,
      );
      await after.press('Close');
      expect(ids(after), isEmpty);
    });

    test('a new document that only Advanced lists', () async {
      final ScreenDriver screen = await local(mode: EditorMode.simple);
      final WorkspaceDoc words = screen.session.open!.workspace.create(
        title: 'words',
        json: fixtureText(WorkspaceDocKind.strings),
        kind: WorkspaceDocKind.strings,
      );
      screen.session.announce(Arrival.server, <ArrivedDocument>[
        (id: words.id, kind: words.kind),
      ]);
      await screen.settle();
      expect(ids(screen), <String>{'arrival'});
      await screen.press('Switch to Advanced');
      expect(screen.session.advanced, isTrue);
      expect(ids(screen), isEmpty);
    });
  });

  group('of a server', () {
    test('the server changed the open document too', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open();
      await _changeOnBothSides(server, screen);
      final String name = screen.session.open!.workspace.active!.title;
      expect(screen.shows('$name changed on the server too.'), isTrue);
      expect(screen.shows('Keep mine'), isFalse);
      await screen.press('Choose');
      expect(screen.page.window.hasFocus, isTrue);
      expect(ids(screen), isEmpty, reason: 'Changes asks by itself.');
      expect(screen.shows('Keep mine'), isTrue);
      screen.session.ui.showTab(SideTab.library);
      await screen.settle();
      expect(ids(screen), hasLength(1));
      await screen.press('Choose');
      await screen.press('Use server copy, $name');
      await screen.until(() => ids(screen).isEmpty);
      expect(screen.shows('$name is the server copy now'), isTrue);
      await screen.press('Undo');
      await screen.until(() => screen.shows('Keep mine'));
      await screen.press('Keep mine, $name');
      await screen.until(() => !screen.shows('Keep mine'));
      expect(screen.session.attention.publish!.count, 1);
    });

    test('a choice in another document', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open();
      await _changeOnBothSides(server, screen);
      final Workspace workspace = screen.session.open!.workspace;
      screen.session.documents.open(
        workspace.docs
            .firstWhere((WorkspaceDoc doc) => doc.id != workspace.activeId)
            .id,
      );
      await screen.settle();
      expect(screen.shows('1 document needs a choice.'), isTrue);
      await screen.press('Choose');
      expect(screen.page.widgets<ChangesView>(), hasLength(1));
    });

    test('the pairing ended', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open();
      server.revoke();
      await screen.until(() => ids(screen).contains('pairing'));
      expect(screen.shows('The pairing with Twin Peaks ended.'), isTrue);
      expect(screen.shows('Pairing ended'), isTrue);
      await screen.press('Pair again');
      expect(screen.page.widgets<PairPage>(), hasLength(1));
      expect(ids(screen), isEmpty, reason: 'Its page is open already.');
      await screen.press('Cancel');
      expect(ids(screen), contains('pairing'));
    });

    test('the server refused what was published', () async {
      final MemoryServer server = MemoryServer()..rejects = true;
      final ScreenDriver screen = await server.open();
      await _changeMenu(screen);
      await screen.press('Publish, 1');
      await screen.until(() => ids(screen).contains('rejected'));
      expect(screen.shows('The server refused 1 of 1 change.'), isTrue);
      await screen.press('Show changes');
      expect(screen.page.widgets<ChangesView>(), hasLength(1));

      server.rejects = false;
      await screen.press('Publish, 1');
      await screen.until(() => ids(screen).isEmpty);
      expect(screen.session.attention.publish!.count, 0);
    });

    test('nothing answers for more than five seconds', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open();
      server.trouble = 'unreachable';
      await screen.until(() => screen.shows('Not reachable'));
      expect(ids(screen), isEmpty, reason: 'A short break is no notice.');
      await screen.until(
        () => ids(screen).contains('unreachable'),
        within: Attention.patience + const Duration(seconds: 3),
      );
      server.trouble = null;
      await screen.press('Try now');
      await screen.until(() => ids(screen).isEmpty);
      expect(screen.shows('Online'), isTrue);
    });

    test('a server that never answered, asked again and again', () async {
      final MemoryServer server = MemoryServer();
      final MemoryStorage storage = MemoryStorage();
      final ScreenDriver first = await server.open(
        host: server.host(storage: storage),
      );
      final String address = '#/server/${first.session.open!.serverId}';
      server
        ..trouble = 'unreachable'
        ..silence = const Duration(seconds: 2);
      final ScreenDriver screen = await ScreenDriver.open(
        host: server.host(storage: storage),
        address: address,
      );
      expect(screen.shows('Connecting'), isTrue);
      await screen.until(() => screen.shows('Not reachable'));
      for (int second = 0; second < 8; second++) {
        await screen.wait(const Duration(seconds: 1));
        expect(screen.shows('Not reachable'), isTrue);
      }
      expect(ids(screen), contains('unreachable'));
    });

    test('the server does not allow the page', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open();
      server.trouble = 'origin-not-allowed';
      await screen.until(() => ids(screen).contains('refused'));
      await screen.press('Copy the address to allow');
      expect(screen.page.window.clipboard, screen.host.page.origin);
    });

    test('another tab took the connection', () async {
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open();
      server.trouble = 'replaced';
      await screen.until(() => ids(screen).contains('connection-taken'));
      expect(
        screen.shows('Another tab uses the connection to Twin Peaks.'),
        isTrue,
      );
      server.trouble = null;
      await screen.press('Connect here');
      await screen.until(() => ids(screen).isEmpty);
      expect(screen.shows('Online'), isTrue);
    });

    test('the browser does not keep the state of the server', () async {
      final MemoryStorage storage = MemoryStorage();
      final MemoryServer server = MemoryServer();
      final ScreenDriver screen = await server.open(
        host: MemoryHost(
          storage: storage,
          workspaces: _Database.new,
          connect: server.connect,
        ),
      );
      await _changeMenu(screen);
      storage.full = true;
      server.edit(
        'hologram',
        'arrived',
        jsonDecode(fixtureText(WorkspaceDocKind.hologram)),
      );
      await screen.until(() => ids(screen).contains('state-not-kept'));
      storage.full = false;
      await screen.press('Publish');
      await screen.until(() => !ids(screen).contains('state-not-kept'));
    });

    test('the pairing ends soon', () async {
      final ScreenDriver screen = await MemoryServer().open(
        lifetime: const Duration(days: 2, hours: 1),
      );
      expect(ids(screen), <String>{'expiry'});
      await screen.press('Close');
      expect(ids(screen), isEmpty);
    });
  });

  test('the most urgent one stands first', () async {
    final MemoryStorage storage = MemoryStorage();
    final ScreenDriver screen = await local(host: MemoryHost(storage: storage));
    screen.session.go(
      '#/workspace/00000000-0000-4000-8000-000000000001/document/00000000-0000-4000-8000-000000000002',
    );
    await screen.settle();
    expect(ids(screen), <String>{'link'});
    storage.full = true;
    await screen.edit('View range', '20');
    await screen.key('s', mod: true);
    await screen.until(() => ids(screen).length == 2);
    expect(screen.session.attention.matters.first.id, 'not-saved');
    expect(screen.session.attention.matters.last.id, 'link');
  });
}

/// The first menu of the server changes here. Returns it as it was.
Future<WorkspaceDoc> _changeMenu(ScreenDriver screen) async {
  final WorkspaceDoc menu = screen.session.open!.workspace.docs.firstWhere(
    (WorkspaceDoc document) => document.kind == WorkspaceDocKind.menu,
  );
  screen.session.documents.open(menu.id);
  await screen.settle();
  await screen.edit('Offset X', '1');
  await screen.until(() => screen.session.attention.publish!.count > 0);
  return menu;
}

/// One menu changes here and on the server.
Future<void> _changeOnBothSides(
  MemoryServer server,
  ScreenDriver screen,
) async {
  final WorkspaceDoc menu = await _changeMenu(screen);
  server.edit('menu', menu.runtimeId!, <String, Object?>{
    ...jsonDecode(menu.json) as Map<String, Object?>,
    'maxDistance': 12,
  });
  await screen.until(() => screen.session.attention.matters.isNotEmpty);
}

/// A store apart from localStorage, as the one of a browser is.
final class _Database implements WorkspaceRepository {
  final Map<String, String> _values = <String, String>{};

  /// No write comes to an end while this is set.
  bool stuck = false;

  @override
  String? read(String key) => _values[key];

  @override
  FutureOr<bool> write(String key, String value) {
    if (stuck) return Completer<bool>().future;
    _values[key] = value;
    return true;
  }
}
