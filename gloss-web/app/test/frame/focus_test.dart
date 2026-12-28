/// The keyboard has a place to go on from when the control that was used goes
/// away.
library;

import 'package:arcane_ui/workbench.dart' show WorkMotion;
import 'package:gloss_editor/frame/places.dart';
import 'package:gloss_editor/problems/problems_panel.dart';
import 'package:gloss_editor/session/document_view.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';
import '../values/code_screen.dart';

void main() {
  late ScreenDriver screen;

  Future<void> open(List<WorkspaceDocKind> kinds) async =>
      screen = await ScreenDriver.open(host: await fixtureHost(kinds: kinds));

  test('Reset leaves it in the field it was for', () async {
    await open(<WorkspaceDocKind>[WorkspaceDocKind.marker]);
    await screen.edit('Label', 'Market');
    await screen.focus('Reset Label');
    await screen.key('Enter');
    expect(screen.control('Reset Label'), isNull);
    expect(screen.focusedName, 'Label');
  });

  test('Revert leaves it in the text', () async {
    screen = await openCode(WorkspaceDocKind.marker);
    await screen.write('x');
    await screen.focus('Revert');
    await screen.key('Enter');
    expect(screen.control('Revert'), isNull);
    expect(screen.page.window.holdsFocus(Places.code), isTrue);
  });

  test('Problems slides out and leaves it in the middle', () async {
    await open(<WorkspaceDocKind>[WorkspaceDocKind.marker]);
    screen.page.run(() => screen.session.ui.problemsOpen = true);
    await screen.settle();
    await screen.focus('Close');
    await screen.key('Enter');
    expect(screen.page.window.holdsFocus(Places.middle), isTrue);
    expect(screen.page.widgets<ProblemsPanel>(), hasLength(1));
    await screen.wait(WorkMotion.calm);
    expect(screen.page.widgets<ProblemsPanel>(), isEmpty);
  });

  test('another document and another view leave it in the middle', () async {
    await open(<WorkspaceDocKind>[
      WorkspaceDocKind.menu,
      WorkspaceDocKind.marker,
    ]);
    final Workspace workspace = screen.session.open!.workspace;
    screen.page.run(() => screen.page.window.focus(Places.stage));
    expect(screen.page.window.hasFocus, isTrue);
    screen.page.run(() => screen.session.showView(EditorView.code));
    await screen.settle();
    expect(screen.page.window.holdsFocus(Places.middle), isTrue);
    screen.page.run(
      () => screen.session.documents.open(
        fixtureId(workspace, WorkspaceDocKind.marker),
      ),
    );
    await screen.settle();
    expect(screen.page.window.holdsFocus(Places.middle), isTrue);
  });

  test('another language leaves it on the menu', () async {
    await open(<WorkspaceDocKind>[WorkspaceDocKind.marker]);
    await screen.focus('Menu');
    await screen.session.setLocale('de_DE');
    await screen.settle();
    expect(screen.session.locale, 'de_DE');
    expect(screen.page.window.holdsFocus('app-menu'), isTrue);
  });
}
