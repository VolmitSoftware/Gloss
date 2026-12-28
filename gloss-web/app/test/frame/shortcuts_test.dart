/// The key table, the keys of the page and Search say and do the same.
library;

import 'package:arcane_ui/workbench.dart' show WorkKeys;
import 'package:gloss_editor/commands/commands.dart';
import 'package:gloss_editor/commands/key_table.dart';
import 'package:gloss_editor/dialogs/dialogs.dart';
import 'package:gloss_editor/problems/problems_panel.dart';
import 'package:gloss_editor/search/search_palette.dart';
import 'package:gloss_editor/state/editor_store.dart';
import 'package:gloss_editor/state/workspace.dart';
import 'package:test/test.dart';

import '../support/editor_fixture.dart';
import '../support/screen_driver.dart';

void main() {
  Future<ScreenDriver> menu() async => ScreenDriver.open(
    host: await fixtureHost(
      kinds: const <WorkspaceDocKind>[
        WorkspaceDocKind.menu,
        WorkspaceDocKind.scoreboard,
      ],
    ),
  );

  EditorStore store(ScreenDriver screen) => screen.session.open!.store;

  test('no key means two things in one place', () {
    // Keys of a group also have to be free of the ones that count
    // everywhere. Code uses the key of Save now to apply its text.
    const Map<KeyGroup, Set<KeyGroup>> together = <KeyGroup, Set<KeyGroup>>{
      KeyGroup.everywhere: <KeyGroup>{},
      KeyGroup.lists: <KeyGroup>{KeyGroup.everywhere},
      KeyGroup.stage: <KeyGroup>{KeyGroup.everywhere},
      KeyGroup.canvas: <KeyGroup>{KeyGroup.everywhere, KeyGroup.stage},
      KeyGroup.play: <KeyGroup>{KeyGroup.everywhere, KeyGroup.stage},
      // The picture has the focus there and takes every key of the game.
      KeyGroup.world: <KeyGroup>{},
      KeyGroup.properties: <KeyGroup>{KeyGroup.everywhere},
      KeyGroup.code: <KeyGroup>{KeyGroup.everywhere},
    };
    for (final MapEntry<KeyGroup, Set<KeyGroup>> place in together.entries) {
      final Map<String, String> taken = <String, String>{};
      for (final Shortcut shortcut in KeyTable.all) {
        if (shortcut.group != place.key &&
            !place.value.contains(shortcut.group)) {
          continue;
        }
        for (final String keys in <String>[shortcut.keys, ...shortcut.also]) {
          final String? other = taken[keys];
          if (other == 'save' && shortcut.id == 'apply') continue;
          expect(other, isNull, reason: '$keys: $other and ${shortcut.id}');
          taken[keys] = shortcut.id;
        }
      }
    }
  });

  test('a set of keys is shown with all of them', () async {
    final ScreenDriver screen = await menu();
    screen.page.run(screen.session.dialogs.shortcuts);
    await screen.settle();
    final List<String> keys = <String>[
      for (final WorkKeys line in screen.page.widgets<WorkKeys>())
        line.keys.join(' '),
    ];
    // The arrows walk like the letters in Play; in the World two of them turn.
    expect(
      keys,
      containsAll(<String>[
        'W A S D Up Down Left Right',
        'W A S D Up Down',
        'Left Right',
      ]),
    );
    expect(keys, contains('1 2 3 4 5'));
  });

  test('every command of the table runs, and has a name', () async {
    final ScreenDriver screen = await menu();
    store(screen)
      ..addComponent('button')
      ..addComponent('text')
      ..performUndo();
    store(screen).selectAll();
    await screen.settle();
    for (final Shortcut shortcut in KeyTable.all) {
      expect(shortcut.label.text, isNotEmpty);
      final String? id = shortcut.command;
      if (id == null) continue;
      final Command? command = screen.session.commands.find(id);
      expect(command, isNotNull, reason: '${shortcut.id} asks for $id');
      expect(command!.label, isNotEmpty);
    }
  });

  test('letters choose the tab of the document', () async {
    final ScreenDriver screen = await menu();
    await screen.key('e');
    expect(store(screen).view, EditorView.properties);
    await screen.key('p');
    expect(store(screen).view, EditorView.preview);
    await screen.key('c');
    expect(store(screen).view, EditorView.code);
    await screen.key('v');
    expect(store(screen).view, EditorView.visual);
  });

  test('a letter in a field is a letter', () async {
    final ScreenDriver screen = await menu();
    await screen.focus('Offset X');
    final String before = store(screen).codeText;
    await screen.key('7');
    expect(store(screen).codeText == before, isFalse);
    await screen.key('z', mod: true);
    expect(screen.page.focused.value, '0');
    expect(store(screen).codeText, before);
    expect(store(screen).canUndo, isFalse, reason: 'It was one step.');
    await screen.key('z', mod: true, shift: true);
    expect(screen.page.focused.value, isNot('0'));
    await screen.key('n');
    expect(screen.page.widgets<NewDocumentDialog>(), isEmpty);
    await screen.key('k', mod: true);
    expect(screen.page.widgets<SearchPalette>(), hasLength(1));
  });

  test('a text that was refused keeps the keys for Undo', () async {
    final ScreenDriver screen = await menu();
    await screen.edit('Offset X', '7');
    final String after = store(screen).codeText;
    await screen.type('Offset X', '7a');
    await screen.key('z', mod: true);
    expect(store(screen).codeText, after);
  });

  test('dialogs open with their key', () async {
    final ScreenDriver screen = await menu();
    await screen.key('n');
    expect(screen.page.widgets<NewDocumentDialog>(), hasLength(1));
    await screen.key('e');
    expect(store(screen).view, EditorView.visual, reason: 'It is covered.');
    // The letter went into the search of the dialog, which Escape clears first.
    await screen.key('Escape');
    await screen.key('Escape');
    await screen.key('?', shift: true);
    expect(screen.page.widgets<ShortcutsDialog>(), hasLength(1));
    await screen.key('?', shift: true);
    expect(screen.page.widgets<ShortcutsDialog>(), isEmpty);
  });

  test('columns and Problems open and fold', () async {
    final ScreenDriver screen = await menu();
    await screen.key('[');
    expect(screen.session.ui.sideShown, isFalse);
    await screen.key(']');
    expect(screen.session.ui.dockShown, isFalse);
    await screen.key('j');
    expect(screen.page.widgets<ProblemsPanel>(), hasLength(1));
  });

  test('steps go back and forth', () async {
    final ScreenDriver screen = await menu();
    final String before = store(screen).codeText;
    await screen.key('a', mod: true);
    expect(store(screen).selectionIds, isNotEmpty);
    await screen.key('Delete');
    final String after = store(screen).codeText;
    expect(after, isNot(before));
    await screen.key('z', mod: true);
    expect(store(screen).codeText, before);
    await screen.key('z', mod: true, shift: true);
    expect(store(screen).codeText, after);
    await screen.key('z', mod: true);
    await screen.key('y', mod: true);
    expect(store(screen).codeText, after);
  });

  test('Save now says so, and Shift downloads', () async {
    final ScreenDriver screen = await menu();
    await screen.key('s', mod: true);
    expect(screen.session.toasts.toasts.last.message, 'Saved');
    await screen.key('s', mod: true, shift: true);
    expect(screen.page.desk.saved.single.name, 'menu.json');
  });

  test('F6 goes through the panes', () async {
    final ScreenDriver screen = await menu();
    final List<String?> seen = <String?>[];
    for (int step = 0; step < 5; step++) {
      await screen.key('F6');
      seen.add(screen.session.focusedPane);
    }
    expect(seen.toSet(), hasLength(4));
    expect(seen.first, seen.last);
    await screen.key('F6', shift: true);
    expect(screen.session.focusedPane, seen[3]);
  });

  test('F2 renames the open document', () async {
    final ScreenDriver screen = await menu();
    await screen.key('F2');
    expect(screen.session.ui.renaming, isNotNull);
    await screen.edit('Name', 'Market');
    expect(screen.session.open!.workspace.active!.title, 'Market');
  });

  group('Search', () {
    test('finds a command and runs it', () async {
      final ScreenDriver screen = await menu();
      await screen.key('k', mod: true);
      await screen.type('Search', 'code');
      expect(screen.shows('Code'), isTrue);
      await screen.key('Enter');
      expect(screen.page.widgets<SearchPalette>(), isEmpty);
      expect(store(screen).view, EditorView.code);
    });

    test('arrows choose, and nothing found says so', () async {
      final ScreenDriver screen = await menu();
      await screen.press('Search');
      await screen.type('Search', 'appearance');
      await screen.key('ArrowDown');
      await screen.key('Enter');
      expect(screen.session.themeChoice.name, isNot('system'));
      await screen.key('k', mod: true);
      await screen.type('Search', 'qqqq');
      expect(screen.shows('Nothing matches'), isTrue);
    });
  });
}
