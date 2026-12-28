/// Escape closes what is on top, one layer at a time.
library;

import 'package:gloss_editor/dialogs/dialogs.dart';
import 'package:gloss_editor/problems/problems_panel.dart';
import 'package:gloss_editor/search/search_palette.dart';
import 'package:gloss_editor/session/editor_ui.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';

import 'package:gloss_editor/state/editor_store.dart' show StoreSelection;

void main() {
  Future<ScreenDriver> menu({double width = 1440}) async => ScreenDriver.open(
    host: await fixtureHost(
      kinds: const <WorkspaceDocKind>[WorkspaceDocKind.menu],
    ),
    width: width,
  );

  test('a question, then the dialog under it, then the selection', () async {
    final ScreenDriver screen = await menu();
    final EditorUi ui = screen.session.ui;
    await screen.key('a', mod: true);
    await screen.press('Images');
    final Future<bool> answer = screen.session.dialogs.ask(
      title: 'Delete 3 images?',
      confirmLabel: 'Delete',
      destructive: true,
    );
    await screen.settle();
    screen.page.dialog('Delete 3 images?').mustExist();

    await screen.key('Escape');
    expect(await answer, isFalse);
    screen.page.dialog('Delete 3 images?').mustBeGone();
    expect(screen.page.widgets<ImagesDialog>(), hasLength(1));

    await screen.key('Escape');
    expect(ui.covered, isFalse);
    expect(screen.session.open!.store.selectionIds, isNotEmpty);

    await screen.key('Escape');
    expect(screen.session.open!.store.selectionIds, isEmpty);
  });

  test('Search', () async {
    final ScreenDriver screen = await menu();
    await screen.key('k', mod: true);
    await screen.type('Search', 'code');
    await screen.key('Escape');
    expect(screen.page.widgets<SearchPalette>(), isEmpty);
  });

  test('a menu of the toolbar', () async {
    final ScreenDriver screen = await menu();
    await screen.press('Menu');
    expect(screen.menuItems, isNotEmpty);
    await screen.key('Escape');
    expect(screen.menuItems, isEmpty);
  });

  test('the box of the sample person', () async {
    final ScreenDriver screen = await menu();
    await screen.press('Sample');
    expect(screen.shows('Game mode'), isTrue);
    await screen.key('Escape');
    expect(screen.shows('Game mode'), isFalse);
  });

  test('a name that is being typed keeps the old one', () async {
    final ScreenDriver screen = await menu();
    await screen.key('F2');
    await screen.type('Name', 'Market');
    await screen.key('Escape');
    expect(screen.session.ui.renaming, isNull);
    expect(screen.session.open!.workspace.active!.title, 'menu');
  });

  test('drawers and the sheet of a narrow window', () async {
    final ScreenDriver screen = await menu(width: 390);
    await screen.press('Show library');
    await screen.key('Escape');
    expect(screen.session.ui.sideDrawer, isFalse);
    await screen.press('No problems');
    expect(screen.page.widgets<ProblemsPanel>(), hasLength(1));
    await screen.key('Escape');
    expect(screen.page.widgets<ProblemsPanel>(), isEmpty);
  });
}
