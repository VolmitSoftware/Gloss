/// Tabs, columns and drawers of the frame at the widths of a desk, a tablet
/// and a phone.
library;

import 'package:arcane_ui/workbench.dart' show WorkMotion;
import 'package:gloss_editor/dialogs/dialogs.dart';
import 'package:gloss_editor/frame/stage_view.dart';
import 'package:gloss_editor/library/changes_view.dart';
import 'package:gloss_editor/library/contents_view.dart';
import 'package:gloss_editor/library/library_view.dart';
import 'package:gloss_editor/problems/problems_panel.dart';
import 'package:gloss_editor/property/property_page.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_server.dart';
import '../support/screen_driver.dart';

void main() {
  Future<ScreenDriver> open(
    WorkspaceDocKind kind, {
    double width = 1440,
    EditorMode mode = EditorMode.advanced,
  }) async => ScreenDriver.open(
    host: await fixtureHost(kinds: <WorkspaceDocKind>[kind]),
    width: width,
    mode: mode,
  );

  EditorView view(ScreenDriver screen) => screen.session.open!.store.view;

  group('tabs of a document', () {
    test('the dock shows what the middle does not', () async {
      final ScreenDriver screen = await open(WorkspaceDocKind.scoreboard);
      expect(view(screen), EditorView.visual);
      expect(screen.session.dockContent, DockContent.properties);
      expect(screen.page.widgets<StageView>(), hasLength(1));
      expect(screen.page.widgets<PropertyPage>(), hasLength(1));

      await screen.press('Properties');
      expect(view(screen), EditorView.properties);
      expect(screen.session.dockContent, DockContent.stage);

      await screen.press('Code');
      expect(screen.session.dockContent, DockContent.stage);
      expect(screen.page.widgets<PropertyPage>(), isEmpty);
    });

    test('Play of a menu has its actions in the dock', () async {
      final ScreenDriver screen = await open(WorkspaceDocKind.menu);
      await screen.press('Play');
      expect(view(screen), EditorView.preview);
      expect(screen.session.dockContent, DockContent.play);
      expect(screen.shows('Actions'), isTrue);
    });

    test('a container preview has Simulation beside Properties', () async {
      final ScreenDriver screen = await open(WorkspaceDocKind.containerPreview);
      await screen.press('Simulation');
      expect(screen.session.ui.dockPage, isNot('properties'));
      expect(screen.page.widgets<PropertyPage>(), isEmpty);
    });
  });

  group('columns', () {
    test('fold and open with their buttons and stay so', () async {
      final ScreenDriver screen = await open(WorkspaceDocKind.scoreboard);
      await screen.press('Hide library');
      expect(screen.session.ui.panes.sideOpen, isFalse);
      expect(screen.control('Show library'), isNotNull);
      await screen.press('Hide properties');
      expect(screen.session.ui.panes.dockOpen, isFalse);
      expect(
        screen.host.storage.getItem('gloss.panes.v1'),
        contains('"dockOpen":false'),
      );
      await screen.press('Show properties');
      expect(screen.session.ui.panes.dockOpen, isTrue);
    });

    test('have a tab for the changes of a server only', () async {
      final ScreenDriver local = await open(WorkspaceDocKind.scoreboard);
      expect(local.control('Changes'), isNull);
      expect(local.page.widgets<LibraryView>(), hasLength(1));
      await local.press('Contents');
      expect(local.page.widgets<ContentsView>(), hasLength(1));

      final ScreenDriver server = await MemoryServer().open();
      await server.press('Changes');
      expect(server.page.widgets<ChangesView>(), hasLength(1));
    });

    test('lie over the work where there is no room', () async {
      final ScreenDriver screen = await open(
        WorkspaceDocKind.scoreboard,
        width: 1000,
      );
      expect(screen.session.ui.dockShown, isFalse);
      await screen.press('Show properties');
      expect(screen.session.ui.dockDrawer, isTrue);
      await screen.key('Escape');
      expect(screen.session.ui.dockDrawer, isFalse);

      await screen.resize(390);
      expect(screen.control('Hide properties'), isNull);
      expect(screen.control('Show properties'), isNull);
      await screen.press('Show library');
      expect(screen.session.ui.sideDrawer, isTrue);
      await screen.key('Escape');
      expect(screen.session.ui.sideDrawer, isFalse);
    });
  });

  group('on a phone', () {
    test('a tab of its own holds what only the dock has', () async {
      final ScreenDriver screen = await open(
        WorkspaceDocKind.containerPreview,
        width: 390,
      );
      await screen.press('Simulation');
      expect(screen.session.ui.frontPage, isNotNull);
      expect(screen.page.widgets<PropertyPage>(), isEmpty);
      await screen.press('Properties');
      expect(screen.page.widgets<PropertyPage>(), hasLength(1));
    });

    test('the tools of the bar are in one menu', () async {
      final ScreenDriver screen = await open(
        WorkspaceDocKind.scoreboard,
        width: 390,
      );
      expect(screen.control('Import'), isNull);
      await screen.press('More');
      expect(
        screen.menuItems,
        containsAll(<String>['New document', 'Import', 'Images', 'Simple']),
      );
      await screen.press('Images');
      expect(screen.page.widgets<ImagesDialog>(), hasLength(1));
    });
  });

  test('Problems opens under the document', () async {
    final ScreenDriver screen = await open(WorkspaceDocKind.scoreboard);
    await screen.press('No problems');
    expect(screen.page.widgets<ProblemsPanel>(), hasLength(1));
    await screen.press('No problems');
    // It slides out first.
    await screen.wait(WorkMotion.calm);
    expect(screen.page.widgets<ProblemsPanel>(), isEmpty);
  });

  test('Undo names the step and takes it back', () async {
    final ScreenDriver screen = await open(WorkspaceDocKind.hologram);
    expect(screen.enabled('Undo'), isFalse);
    final EditorStore store = screen.session.open!.store;
    final String before = store.codeText;
    await screen.edit('View range', '20');
    expect(store.codeText, isNot(before));
    screen.page.button(RegExp('^Undo ')).tap();
    await screen.settle();
    expect(store.codeText, before);
    expect(screen.page.button(RegExp('^Redo ')).isDisabled, isFalse);
  });

  group('Menu', () {
    test('switches the mode, the colours and the language', () async {
      final ScreenDriver screen = await open(WorkspaceDocKind.scoreboard);
      await screen.press('Menu');
      await screen.press('Simple');
      expect(screen.session.advanced, isFalse);

      await screen.press('Menu');
      await screen.press('Light');
      expect(screen.session.isDark, isFalse);
      expect(screen.host.page.stamped!.dark, isFalse);
      await screen.press('Menu');
      await screen.press('Dark');
      expect(screen.session.isDark, isTrue);

      await screen.press('Menu');
      await screen.press('Language');
      await screen.press('עברית');
      await screen.until(() => screen.session.locale == 'he_IL');
      expect(screen.session.isRightToLeft, isTrue);
      expect(screen.control('Library'), isNull);
      expect(screen.host.page.stamped!.locale.code, 'he_IL');
    });
  });

  test('the page is called after the open document', () async {
    final ScreenDriver screen = await open(WorkspaceDocKind.hologram);
    String title() => screen.host.page.title;
    expect(title(), 'hologram, Gloss Editor');
    final String id = screen.session.open!.workspace.activeId!;
    screen.page.run(() => screen.session.documents.rename(id, 'Spawn sign'));
    await screen.settle();
    expect(title(), 'Spawn sign, Gloss Editor');
    screen.page.run(() => screen.session.go('#/'));
    await screen.settle();
    expect(title(), 'Gloss Editor');
  });

  test('a kind of Advanced leaves with the mode', () async {
    final ScreenDriver screen = await ScreenDriver.open(
      host: await fixtureHost(
        kinds: <WorkspaceDocKind>[
          WorkspaceDocKind.strings,
          WorkspaceDocKind.scoreboard,
        ],
      ),
    );
    expect(screen.session.open!.workspace.active!.title, 'strings');
    await screen.press('Menu');
    await screen.press('Simple');
    expect(screen.session.open!.workspace.active!.title, 'scoreboard');
  });

  test('an empty workspace offers the first steps', () async {
    final ScreenDriver screen = await open(WorkspaceDocKind.scoreboard);
    screen.session.documents.delete();
    await screen.settle();
    expect(screen.shows('No documents yet'), isTrue);
    await screen.press('Undo');
    expect(screen.shows('scoreboard'), isTrue);
    screen.session.documents.delete();
    await screen.settle();
    await screen.press('New document');
    expect(screen.page.widgets<NewDocumentDialog>(), hasLength(1));
  });
}
