/// A new name for a document of a server gives its file a new name.
library;

import 'dart:convert';

import 'package:gloss_editor/model/model.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/memory_server.dart';
import '../support/screen_driver.dart';

Workspace _workspace(ScreenDriver screen) => screen.session.open!.workspace;

void main() {
  final RegExp said = RegExp('^ *"Renamed .*', multiLine: true);

  test('says once which file it gives, and Undo takes both back', () async {
    final ScreenDriver screen = await MemoryServer().open();
    final WorkspaceDoc menu = _workspace(screen).docs
        .firstWhere((WorkspaceDoc doc) => doc.kind == WorkspaceDocKind.menu);
    final String title = menu.title;
    final String file = menu.runtimeId!;
    final String next = '${file.split('/').first}/friday-event';
    screen.page.run(
      () => screen.session.documents.rename(menu.id, 'Friday event'),
    );
    await screen.settle();
    expect(
      <String>[
        for (final Match line in said.allMatches(screen.page.outline))
          line.group(0)!.trim(),
      ],
      <String>['"Renamed $title, its file is now menus/$next.json"'],
    );
    await screen.press('Undo');
    await screen.settle();
    expect((menu.title, menu.runtimeId), (title, file));
    expect(said.hasMatch(screen.page.outline), isFalse);
  });

  test('names what leads to a menu and changed with it', () async {
    final ScreenDriver screen = await MemoryServer().open();
    final EditorStore store = screen.session.open!.store;
    final WorkspaceDoc menu = _workspace(screen).docs
        .firstWhere((WorkspaceDoc doc) => doc.kind == WorkspaceDocKind.menu);
    screen.page.run(() {
      store.newDocument(name: 'Signpost');
      store.editComponent(store.addComponent('button')!, 'add route', (
        HuiComponent component,
      ) {
        (component.data as HuiButtonData).actions.add(
          HuiNavigateAction(menu.runtimeId!, 'push'),
        );
      });
      store.flushAutosave();
    });
    await screen.settle();
    screen.page.run(
      () => screen.session.documents.rename(menu.id, 'Friday event'),
    );
    await screen.settle();
    expect(
      said.allMatches(screen.page.outline).single.group(0),
      contains('friday-event.json. Also changed: 1 menu link'),
    );
  });

  test('that is taken changes nothing and says why', () async {
    final MemoryServer server = MemoryServer();
    final ScreenDriver screen = await server.open();
    final WorkspaceDoc menu = _workspace(screen).docs
        .firstWhere((WorkspaceDoc doc) => doc.runtimeId == 'shop/main');
    final String title = menu.title;
    server.edit('menu', 'shop/taken', jsonDecode(menu.json));
    await screen.until(
      () =>
          _workspace(screen).docs
              .any((WorkspaceDoc doc) => doc.runtimeId == 'shop/taken'),
    );
    screen.page.run(() => screen.session.documents.rename(menu.id, 'Taken'));
    await screen.settle();
    screen.expectText('A menu already uses "shop/taken".');
    expect((menu.title, menu.runtimeId), (title, 'shop/main'));
  });
}
