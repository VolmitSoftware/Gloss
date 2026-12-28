/// The small dialogs: another runtime id, another folder, the list of keys and
/// Help.
library;

import 'dart:convert';

import 'package:gloss_editor/commands/key_table.dart';
import 'package:gloss_editor/dialogs/dialogs.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/memory_host.dart';
import '../support/screen_driver.dart';

String _leadingTo(String? menu) => jsonEncode(<String, Object?>{
  'offset': <num>[0, 0, 0],
  'components': <Object?>[
    <String, Object?>{
      'id': 'go',
      'offset': <num>[0, 0, 0],
      'data': <String, Object?>{
        'type': 'button',
        'icon': <String, Object?>{'type': 'text', 'text': 'Go'},
        'actions': <Object?>[
          if (menu != null)
            <String, Object?>{
              'type': 'navigate',
              'target': menu,
              'mode': 'push',
            },
        ],
      },
    },
  ],
});

/// Two menus, of which `bank` leads to `shop`, and the folder Towns.
Future<ScreenDriver> _open({
  double width = 1440,
  String address = '#/workspace',
}) async {
  final MemoryHost host = MemoryHost();
  final Workspace workspace = await Workspace.open(
    repository: host.openWorkspaces(),
  );
  workspace
    ..create(
      title: 'Bank',
      runtimeId: 'bank',
      json: _leadingTo('shop'),
      kind: WorkspaceDocKind.menu,
    )
    ..create(
      title: 'Shop',
      runtimeId: 'shop',
      json: _leadingTo(null),
      kind: WorkspaceDocKind.menu,
    )
    ..createFolder(title: 'Towns');
  await workspace.writesSettled;
  workspace.dispose();
  return ScreenDriver.open(host: host, width: width, address: address);
}

WorkspaceDoc _doc(ScreenDriver screen, String title) => screen
    .session
    .open!
    .workspace
    .docs
    .firstWhere((WorkspaceDoc doc) => doc.title == title);

void main() {
  test('another runtime id takes the links along, both ways', () async {
    final ScreenDriver screen = await _open();
    screen.page.run(
      () => screen.session.dialogs.runtimeId(_doc(screen, 'Shop').id),
    );
    await screen.settle();
    expect(screen.enabled('Change'), isFalse);
    await screen.type('Runtime id', 'bank');
    screen.expectText('already uses "bank"');
    expect(screen.enabled('Change'), isFalse);
    await screen.type('Runtime id', 'Market Place');
    screen
      ..expectText('menus/Market-Place.json')
      ..expectText('Also changes: 1 menu link');
    await screen.press('Change');
    expect(screen.page.widgets<RuntimeIdDialog>(), isEmpty);
    expect(_doc(screen, 'Shop').runtimeId, 'Market-Place');
    expect(_doc(screen, 'Bank').json, contains('"Market-Place"'));
    await screen.press('Undo');
    expect(_doc(screen, 'Shop').runtimeId, 'shop');
    expect(_doc(screen, 'Bank').json, contains('"shop"'));
  });

  test('documents go into a folder, also one that is made there', () async {
    final ScreenDriver screen = await _open();
    final Workspace workspace = screen.session.open!.workspace;
    final String shop = _doc(screen, 'Shop').id;
    screen.page.run(() => screen.session.dialogs.move(<String>[shop]));
    await screen.settle();
    expect(screen.enabled('Move'), isFalse, reason: 'It is there already.');
    await screen.type('Search folders', 'zzz');
    screen.expectText('Nothing matches');
    await screen.type('Search folders', 'tow');
    await screen.press('Towns');
    await screen.press('Move');
    expect(
      workspace.byId(shop)!.folderId,
      workspace.folders
          .firstWhere((WorkspaceFolder f) => f.title == 'Towns')
          .id,
    );
    await screen.press('Undo');
    expect(workspace.byId(shop)!.folderId, isNull);

    screen.page.run(() => screen.session.dialogs.move(<String>[shop]));
    await screen.settle();
    await screen.press('New folder');
    expect(workspace.folders, hasLength(2));
    await screen.press('Move');
    expect(workspace.byId(shop)!.folderId, isNotNull);
  });

  test('Enter takes the folder that was searched for', () async {
    final ScreenDriver screen = await _open();
    final Workspace workspace = screen.session.open!.workspace;
    final String shop = _doc(screen, 'Shop').id;
    screen.page.run(() => screen.session.dialogs.move(<String>[shop]));
    await screen.settle();
    await screen.type('Search folders', 'zzz');
    await screen.key('Enter');
    expect(screen.page.widgets<MoveDialog>(), isNotEmpty);
    await screen.type('Search folders', 'tow');
    await screen.key('Enter');
    expect(screen.page.widgets<MoveDialog>(), isEmpty);
    expect(workspace.byId(shop)!.folderId, workspace.folders.single.id);
  });

  test('the list of keys is the table of keys', () async {
    final ScreenDriver screen = await _open();
    await screen.key('?');
    expect(screen.page.widgets<ShortcutsDialog>(), isNotEmpty);
    for (final Shortcut shortcut in KeyTable.all) {
      screen.expectText(shortcut.label.text);
    }
    await screen.key('?');
    expect(screen.page.widgets<ShortcutsDialog>(), isEmpty);
  });

  test('Help has the ways to a server and the links', () async {
    final ScreenDriver screen = await _open();
    screen.page.run(screen.session.dialogs.help);
    await screen.settle();
    screen.expectText('Quick start');
    await screen.press('Text formatting');
    screen.expectText('%player_name%');
    await screen.press('Server');
    screen
      ..expectText('/gloss editor pair')
      ..expectText('plugins/Gloss');
  });

  test('deleted documents and folders come back whole', () async {
    final ScreenDriver screen = await _open();
    final EditorSession session = screen.session;
    final Workspace workspace = session.open!.workspace;
    final WorkspaceFolder towns = workspace.folders.single;
    final String shop = _doc(screen, 'Shop').id;
    screen.page.run(() => workspace.moveDocument(shop, towns.id));
    await screen.settle();
    screen.page.run(() => session.documents.delete(shop));
    await screen.settle();
    expect(workspace.byId(shop), isNull);
    await screen.press('Undo');
    expect(workspace.byId(shop)!.folderId, towns.id);
    expect(workspace.byId(shop)!.runtimeId, 'shop');
  });
}
