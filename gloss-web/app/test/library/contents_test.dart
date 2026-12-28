/// Contents as a person uses it: opening, adding, moving and deleting the
/// parts of a document.
library;

import 'package:gloss_editor/kinds/kinds.dart';
import 'package:gloss_editor/kinds/menu/menu_spec.dart';
import 'package:gloss_editor/library/contents_lines.dart';
import 'package:gloss_editor/property/part_tree.dart';
import 'package:gloss_editor/property/specs.dart';
import 'package:gloss_editor/session/editor_mode.dart';
import 'package:gloss_editor/session/editor_session.dart';
import 'package:gloss_editor/session/editor_ui.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/memory_host.dart';
import '../support/screen_driver.dart';

void main() {
  Future<ScreenDriver> open(
    WorkspaceDocKind kind, {
    double width = 1440,
    EditorMode mode = EditorMode.advanced,
    bool touch = false,
  }) async {
    final MemoryHost host = await fixtureHost(kinds: <WorkspaceDocKind>[kind]);
    final ScreenDriver screen = await ScreenDriver.open(
      host: host,
      width: width,
      mode: mode,
      touch: touch,
    );
    screen.page.run(
      () => screen.session.ui.showTab(SideTab.contents, open: true),
    );
    await screen.settle();
    return screen;
  }

  EditorStore store(ScreenDriver screen) => screen.session.open!.store;

  List<ContentsLine> lines(ScreenDriver screen) => contentsLines(
    screen.session.parts!,
    shown: screen.session.ui.part,
    isOpen: screen.session.ui.groupOpen,
  );

  List<String> components(ScreenDriver screen) => <String>[
    for (final Object? component
        in store(screen).json['components']! as List<Object?>)
      (component! as Map<String, Object?>)['id']! as String,
  ];

  group('every kind', () {
    for (final WorkspaceDocKind kind in WorkspaceDocKind.values) {
      test('${kind.name} has a picture for each of its parts', () async {
        final PartTree parts = (await open(kind)).session.parts!;
        expect(<String>[
          for (final PartGroup group in parts.groups)
            for (final OpenPart part in parts.entries(group))
              for (final OpenPart each in <OpenPart>[
                part,
                for (final PartGroup below in group.below)
                  ...parts.entries(below, within: part),
              ])
                if (each.line.icon == null && each.line.leading == null)
                  '${each.ref}',
        ], isEmpty);
      });

      test('${kind.name} lists each of its parts and opens it', () async {
        final ScreenDriver screen = await open(kind);
        final PartTree parts = screen.session.parts!;
        final KindSpec spec = specOf(kind);
        final List<ContentsLine> all = lines(screen);
        expect(
          <String>{for (final ContentsLine line in all) line.id},
          hasLength(all.length),
          reason: 'each line has an id of its own',
        );
        expect(all.first.type, ContentsLineKind.document);
        for (final PartGroup group in parts.groups) {
          final List<OpenPart> entries = parts.entries(group);
          if (entries.isEmpty && group.add.isEmpty) continue;
          expect(
            all.where(
              (ContentsLine line) =>
                  line.type == ContentsLineKind.group &&
                  line.group!.id == group.id,
            ),
            isNotEmpty,
            reason: group.id,
          );
        }
        for (final ContentsLine line in all) {
          if (line.type != ContentsLineKind.part) continue;
          screen.page.run(() => screen.session.editPart(line.part!.ref));
          await screen.settle();
          expect(screen.session.openPart!.ref, line.part!.ref);
        }
        if (spec.groups.isEmpty && spec.page.groups.isNotEmpty) {
          expect(
            all.where(
              (ContentsLine line) => line.type == ContentsLineKind.settings,
            ),
            isNotEmpty,
          );
        }
      });
    }
  });

  for (final double width in const <double>[1440, 390]) {
    group('at $width', () {
      test('a press opens the part', () async {
        final ScreenDriver screen = await open(
          WorkspaceDocKind.menu,
          width: width,
        );
        final String second = components(screen)[1];
        await screen.press(second);
        expect(screen.session.ui.part.key, second);
        expect(store(screen).selectedId, second);
        expect(screen.session.ui.sideDrawer, isFalse);
      });
    });
  }

  group('a menu', () {
    test('Delete takes a component out, and Undo brings it back', () async {
      final ScreenDriver screen = await open(WorkspaceDocKind.menu);
      final List<String> before = components(screen);
      screen.focus(before.first);
      await screen.key('Delete');
      expect(components(screen), before.skip(1));
      await screen.press('Undo');
      expect(components(screen), before);
    });

    test('Mod D copies a component and goes to the copy', () async {
      final ScreenDriver screen = await open(WorkspaceDocKind.menu);
      final List<String> before = components(screen);
      await screen.placeList(lines(screen).length);
      await screen.focus(before.first);
      await screen.key('d', mod: true);
      expect(components(screen), hasLength(before.length + 1));
      expect(screen.focusedName, screen.session.ui.part.key);
      await screen.key('Delete');
      expect(components(screen), before);
    });

    test('Alt with an arrow moves one, as one step', () async {
      final ScreenDriver screen = await open(WorkspaceDocKind.menu);
      final List<String> before = components(screen);
      screen.focus(before.first);
      await screen.key('ArrowDown', alt: true);
      expect(components(screen).take(2), <String>[before[1], before.first]);
      await screen.key('z', mod: true);
      expect(components(screen), before);
    });

    test('+ adds one of the chosen type and opens it', () async {
      final ScreenDriver screen = await open(WorkspaceDocKind.menu);
      final int before = components(screen).length;
      await screen.press('Add to Components');
      await screen.press('Toggle');
      expect(components(screen), hasLength(before + 1));
      expect(screen.session.ui.part.key, components(screen).last);
    });

    test('F2 changes the name of the part under it, not of the file', () async {
      final ScreenDriver screen = await open(WorkspaceDocKind.menu);
      final String id = components(screen).first;
      final String title = screen.session.open!.workspace.active!.title;
      await screen.placeList(lines(screen).length);
      await screen.focus(id);
      await screen.key('F2');
      expect(screen.focusedName, 'Id');
      await screen.key('Escape');
      expect(screen.focusedName, id);
      await screen.key('F2');
      await screen.type('Id', 'front');
      await screen.key('Enter');
      expect(components(screen).first, 'front');
      expect(screen.focusedName, 'front');
      expect(screen.session.open!.workspace.active!.title, title);
    });

    test('Escape in an id that was opened with a press stays there', () async {
      final ScreenDriver screen = await open(WorkspaceDocKind.menu);
      await screen.placeList(lines(screen).length);
      await screen.focus(components(screen).first);
      await screen.key('F2');
      await screen.focus('Id');
      await screen.focus(components(screen).last);
      await screen.focus('Id');
      await screen.key('Escape');
      expect(screen.focusedName, 'Id');
    });

    test('a finger chooses several from the menu of a row', () async {
      final ScreenDriver screen = await open(
        WorkspaceDocKind.menu,
        width: 390,
        touch: true,
      );
      final List<String> all = components(screen);
      screen.page.run(() => store(screen).select(all.first));
      await screen.settle();
      screen.page.run(
        () => screen.session.ui.showTab(SideTab.contents, open: true),
      );
      await screen.settle();
      screen.control(all[1])!.longPress();
      await screen.settle();
      await screen.press('Add to selection');
      expect(store(screen).selectionIds, <String>{all[0], all[1]});
    });
  });

  test('the parts of a look carry its name', () async {
    final ScreenDriver screen = await open(WorkspaceDocKind.scoreboard);
    await screen.press('Add look');
    final String look = screen.session.ui.part.key;
    expect(look, isNotEmpty);
    screen.expectText('Sections, $look');
  });

  test('Simple tells what only Advanced lists', () async {
    final ScreenDriver screen = await open(
      WorkspaceDocKind.entityOverlays,
      mode: EditorMode.simple,
    );
    final ContentsLine hidden = lines(screen).last;
    if (hidden.type == ContentsLineKind.advanced) {
      await screen.press(
        hidden.count == 1
            ? '1 part in Advanced'
            : '${hidden.count} parts in Advanced',
      );
      expect(screen.session.advanced, isTrue);
    }
  });

  test('a place outside its own list takes no part', () async {
    final ScreenDriver screen = await open(WorkspaceDocKind.menu);
    final List<ContentsLine> all = lines(screen);
    final int first =
        all.indexWhere(
          (ContentsLine line) => line.group?.id == MenuSpec.components,
        ) +
        1;
    expect(landingOf(all, first, 0), isNull, reason: 'over the document');
    expect(
      landingOf(all, first, first - 1),
      isNull,
      reason: 'over the heading',
    );
    expect(landingOf(all, first, first), 0);
    expect(landingOf(all, first, first + 1), 1);
    expect(landingOf(all, 0, 3), isNull, reason: 'the document stays');
  });
}
