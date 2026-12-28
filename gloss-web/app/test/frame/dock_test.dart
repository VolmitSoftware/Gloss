/// The dock begins the same way for every kind.
library;

import 'package:arcane_ui/workbench.dart' show WorkBar;
import 'package:gloss_editor/frame/dock.dart';
import 'package:gloss_editor/session/document_view.dart';
import 'package:gloss_editor/state/editor_store.dart' show EditorView;
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';

void main() {
  test('a bar with a name or tabs is on top of every page', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: await fixtureHost(),
    );
    final Workspace workspace = screen.session.open!.workspace;
    for (final WorkspaceDocKind kind in WorkspaceDocKind.values) {
      screen.page.run(
        () => screen.session
          ..documents.open(fixtureId(workspace, kind))
          ..showView(EditorView.visual),
      );
      await screen.settle();
      if (screen.session.dockContent == null) continue;
      expect(screen.page.widgets<Dock>(), isNotEmpty, reason: kind.name);
      final bool parts = screen.session.parts!.groups.isNotEmpty;
      if (parts || screen.session.spec!.dockPages.isNotEmpty) continue;
      expect(
        screen.page.role('heading', 'Properties').all,
        hasLength(1),
        reason: kind.name,
      );
      expect(screen.page.widgets<WorkBar>(), isNotEmpty);
    }
  });
}
