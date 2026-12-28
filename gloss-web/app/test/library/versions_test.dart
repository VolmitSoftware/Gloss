/// Versions: what the server keeps of a document, what differs from the open
/// one, and one step back to it.
library;

import 'dart:convert';

import 'package:gloss_editor/library/versions_dialog.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/memory_server.dart';
import '../support/screen_driver.dart';

WorkspaceDoc _menu(ScreenDriver screen) => screen.session.open!.workspace.docs
    .firstWhere((WorkspaceDoc doc) => doc.kind == WorkspaceDocKind.menu);

/// The newest version has the time of the test, so it is found by where it
/// came from.
String _newest(ScreenDriver screen) =>
    RegExp(r'(?:row|option|treeitem|listitem|button) "([^"]*, server, [^"]*)"')
        .firstMatch(screen.page.outline)!
        .group(1)!;

void main() {
  for (final double width in <double>[1440, 390]) {
    test(
      'an older version comes back, and Undo takes it away at $width',
      () async {
        final MemoryServer server = MemoryServer();
        final ScreenDriver screen = await server.open(width: width);
        final WorkspaceDoc menu = _menu(screen);
        screen.session.documents.open(menu.id);
        await screen.settle();
        final EditorStore store = screen.session.open!.store;
        final Map<String, Object?> first =
            jsonDecode(store.codeText) as Map<String, Object?>;
        server.edit('menu', menu.runtimeId!, <String, Object?>{
          ...first,
          'maxDistance': 12,
        });
        await screen.until(() => store.codeText.contains('"maxDistance": 12'));

        screen.page.run(() => screen.session.dialogs.versions(menu.id));
        await screen.until(() => screen.shows('server, '));
        await screen.press(_newest(screen));
        await screen.until(() => screen.shows('from the open document'));
        await screen.press('Restore');
        expect(screen.page.widgets<VersionsDialog>(), isEmpty);
        expect(jsonDecode(store.codeText), first);
        await screen.press('Undo');
        expect(jsonDecode(store.codeText), containsPair('maxDistance', 12));
      },
    );
  }

  test('a document that never changed has no versions', () async {
    final MemoryServer server = MemoryServer();
    final ScreenDriver screen = await server.open();
    screen.page.run(() => screen.session.dialogs.versions(_menu(screen).id));
    await screen.settle();
    screen.expectText('No stored versions yet');
  });
}
