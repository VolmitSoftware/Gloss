import 'package:arcane_ui/arcane_ui.dart' show BuildContext, KeyPress;
import 'package:arcane_ui/workbench.dart';

import '../l10n/words.dart';

/// Where a key counts. The list of shortcuts has one heading for each.
enum KeyGroup {
  everywhere(Words('Everywhere')),
  lists(Words('Lists')),
  stage(Words('Stage')),
  canvas(Words('Menu canvas')),
  play(Words('Play')),
  world(Words('World')),
  properties(Words('Properties')),
  code(Words('Code'));

  const KeyGroup(this.label);

  final Words label;
}

/// One line of the key table.
final class Shortcut {
  const Shortcut(
    this.id,
    this.keys,
    this.label,
    this.group, {
    this.also = const <String>[],
    this.set = false,
    this.typing = false,
    this.command,
  });

  /// Its own name, so that a stage or a list can ask for its key.
  final String id;

  /// `Mod+Shift+S`, `F2`, `Delete`, `?`. Mod is Cmd on an Apple computer and
  /// Ctrl elsewhere.
  final String keys;

  /// Other keys that do the same, or the rest of a [set].
  final List<String> also;

  /// Whether each key does its own part, such as the four arrows.
  final bool set;
  final Words label;
  final KeyGroup group;

  /// Whether it also counts while a field has the focus.
  final bool typing;

  /// The command that the page runs for it. Null when the part that has the
  /// focus answers the key itself.
  final String? command;

  /// The key for the parts of the kit, which read it and name it.
  WorkShortcut get key => KeyTable._keys[id]!;

  /// Every key of a [set] by its name, after what is held down for all of
  /// them.
  List<String> words(BuildContext context) => <String>[
    ...key.words(context),
    if (set)
      for (final String other in also)
        WorkShortcut(other, label.english).words(context).last,
  ];
}

/// Every key of the editor. The handler of the page, the tooltips, the menus,
/// Search and the list of shortcuts read it, so they cannot differ.
abstract final class KeyTable {
  static const List<Shortcut> all = <Shortcut>[
    Shortcut(
      'search',
      'Mod+K',
      Words('Search'),
      KeyGroup.everywhere,
      typing: true,
      command: 'search.open',
    ),
    Shortcut(
      'library',
      '/',
      Words('Search the library'),
      KeyGroup.everywhere,
      command: 'library.find',
    ),
    Shortcut(
      'undo',
      'Mod+Z',
      Words('Undo'),
      KeyGroup.everywhere,
      command: 'edit.undo',
    ),
    Shortcut(
      'redo',
      'Mod+Shift+Z',
      Words('Redo'),
      KeyGroup.everywhere,
      also: <String>['Ctrl+Y'],
      command: 'edit.redo',
    ),
    Shortcut(
      'save',
      'Mod+S',
      Words('Save now'),
      KeyGroup.everywhere,
      typing: true,
      command: 'file.save',
    ),
    Shortcut(
      'download',
      'Mod+Shift+S',
      Words('Export'),
      KeyGroup.everywhere,
      typing: true,
      command: 'file.download',
    ),
    Shortcut(
      'new',
      'N',
      Words('New document'),
      KeyGroup.everywhere,
      command: 'file.new',
    ),
    Shortcut(
      'design',
      'V',
      Words('Design'),
      KeyGroup.everywhere,
      command: 'view.design',
    ),
    Shortcut(
      'properties',
      'E',
      Words('Properties'),
      KeyGroup.everywhere,
      command: 'view.properties',
    ),
    Shortcut(
      'play',
      'P',
      Words('Play'),
      KeyGroup.everywhere,
      command: 'view.play',
    ),
    Shortcut(
      'code',
      'C',
      Words('Code'),
      KeyGroup.everywhere,
      command: 'view.code',
    ),
    Shortcut(
      'side',
      '[',
      Words('Show or hide the library'),
      KeyGroup.everywhere,
      command: 'view.side',
    ),
    Shortcut(
      'dock',
      ']',
      Words('Show or hide the dock'),
      KeyGroup.everywhere,
      command: 'view.dock',
    ),
    Shortcut(
      'problems',
      'J',
      Words('Problems'),
      KeyGroup.everywhere,
      command: 'help.problems',
    ),
    Shortcut(
      'next-pane',
      'F6',
      Words('Next pane'),
      KeyGroup.everywhere,
      typing: true,
      command: 'view.pane.next',
    ),
    Shortcut(
      'previous-pane',
      'Shift+F6',
      Words('Previous pane'),
      KeyGroup.everywhere,
      typing: true,
      command: 'view.pane.previous',
    ),
    Shortcut(
      'close',
      'Escape',
      Words('Close what is on top'),
      KeyGroup.everywhere,
      typing: true,
    ),
    Shortcut(
      'shortcuts',
      '?',
      Words('Keyboard shortcuts'),
      KeyGroup.everywhere,
      command: 'help.shortcuts',
    ),
    Shortcut(
      'rename',
      'F2',
      Words('Rename'),
      KeyGroup.lists,
      command: 'edit.rename',
    ),
    Shortcut(
      'delete',
      'Delete',
      Words('Delete'),
      KeyGroup.lists,
      also: <String>['Backspace'],
      command: 'edit.delete',
    ),
    Shortcut(
      'duplicate',
      'Mod+D',
      Words('Duplicate'),
      KeyGroup.lists,
      command: 'edit.duplicate',
    ),
    Shortcut('move-up', 'Alt+Up', Words('Move up'), KeyGroup.lists),
    Shortcut('move-down', 'Alt+Down', Words('Move down'), KeyGroup.lists),
    Shortcut(
      'fit',
      '0',
      Words('Reset the view'),
      KeyGroup.stage,
      also: <String>['F'],
    ),
    Shortcut(
      'zoom-in',
      '+',
      Words('Zoom in'),
      KeyGroup.stage,
      also: <String>['='],
    ),
    Shortcut('zoom-out', '-', Words('Zoom out'), KeyGroup.stage),
    Shortcut('pan', 'Space', Words('Pan while dragging'), KeyGroup.stage),
    Shortcut('pause', 'K', Words('Play or pause'), KeyGroup.stage),
    Shortcut('again', 'R', Words('Again'), KeyGroup.stage),
    Shortcut(
      'select-all',
      'Mod+A',
      Words('Select all components'),
      KeyGroup.canvas,
      command: 'selection.all',
    ),
    Shortcut(
      'nudge',
      'Up',
      Words('Move the selection'),
      KeyGroup.canvas,
      also: <String>['Down', 'Left', 'Right'],
      set: true,
    ),
    Shortcut(
      'nudge-far',
      'Shift+Up',
      Words('Move the selection in big steps'),
      KeyGroup.canvas,
      also: <String>['Shift+Down', 'Shift+Left', 'Shift+Right'],
      set: true,
    ),
    Shortcut(
      'click',
      'Enter',
      Words('Left click at the crosshair'),
      KeyGroup.play,
    ),
    Shortcut(
      'shift-click',
      'Shift+Enter',
      Words('Shift-click at the crosshair'),
      KeyGroup.play,
    ),
    Shortcut(
      'overlays',
      '1',
      Words('Overlays'),
      KeyGroup.play,
      also: <String>['2', '3', '4', '5'],
      set: true,
    ),
    Shortcut(
      'walk',
      'W',
      Words('Walk'),
      KeyGroup.play,
      also: <String>['A', 'S', 'D', 'Up', 'Down', 'Left', 'Right'],
      set: true,
    ),
    Shortcut(
      'world-walk',
      'W',
      Words('Walk'),
      KeyGroup.world,
      also: <String>['A', 'S', 'D', 'Up', 'Down'],
      set: true,
    ),
    Shortcut(
      'look-around',
      'Left',
      Words('Look around'),
      KeyGroup.world,
      also: <String>['Right'],
      set: true,
    ),
    Shortcut('world-jump', 'Space', Words('Jump'), KeyGroup.world),
    Shortcut('world-sneak', 'Shift+W', Words('Sneak'), KeyGroup.world),
    Shortcut(
      'world-slot',
      '1',
      Words('Item in the hand'),
      KeyGroup.world,
      also: <String>['2', '3', '4', '5', '6', '7', '8', '9'],
      set: true,
    ),
    Shortcut('world-throw', 'Q', Words('Throw the item'), KeyGroup.world),
    Shortcut(
      'world-chat',
      'T',
      Words('Chat'),
      KeyGroup.world,
      also: <String>['Enter'],
    ),
    Shortcut('world-command', '/', Words('Command'), KeyGroup.world),
    Shortcut('world-players', 'Tab', Words('Player list'), KeyGroup.world),
    Shortcut(
      'find',
      'Mod+F',
      Words('Search settings'),
      KeyGroup.properties,
      typing: true,
      command: 'edit.find',
    ),
    Shortcut(
      'next-entry',
      'Mod+Enter',
      Words('Add an entry after this one'),
      KeyGroup.properties,
      typing: true,
    ),
    Shortcut('bold', 'Mod+B', Words('Bold'), KeyGroup.properties, typing: true),
    Shortcut(
      'italic',
      'Mod+I',
      Words('Italic'),
      KeyGroup.properties,
      typing: true,
    ),
    Shortcut(
      'underlined',
      'Mod+U',
      Words('Underlined'),
      KeyGroup.properties,
      typing: true,
    ),
    Shortcut('apply', 'Mod+S', Words('Apply'), KeyGroup.code, typing: true),
    Shortcut(
      'complete',
      'Ctrl+Space',
      Words('Suggestions'),
      KeyGroup.code,
      typing: true,
    ),
    Shortcut('code-find', 'Mod+F', Words('Find'), KeyGroup.code, typing: true),
    Shortcut(
      'code-line',
      'Mod+G',
      Words('Go to line'),
      KeyGroup.code,
      typing: true,
    ),
    Shortcut(
      'code-key',
      'Mod+I',
      Words('Explain the key'),
      KeyGroup.code,
      typing: true,
    ),
  ];

  static final Map<String, Shortcut> _byId = <String, Shortcut>{
    for (final Shortcut shortcut in all) shortcut.id: shortcut,
  };
  static final Map<String, Shortcut> _byCommand = <String, Shortcut>{
    for (final Shortcut shortcut in all)
      if (shortcut.command case final String command) command: shortcut,
  };

  /// Once for all languages: the parts that name a key bring a label.
  static final Map<String, WorkShortcut> _keys = <String, WorkShortcut>{
    for (final Shortcut shortcut in all)
      shortcut.id: WorkShortcut(
        shortcut.keys,
        shortcut.label.english,
        also: shortcut.also,
        restsWhileTyping: !shortcut.typing,
      ),
  };

  static Shortcut of(String id) => _byId[id]!;

  /// The command of Undo or Redo when [press] is its key, in a field too.
  static String? stepOf(KeyPress press) => <String?>[
    for (final Shortcut shortcut in <Shortcut>[of('undo'), of('redo')])
      if (WorkShortcut(
        shortcut.keys,
        shortcut.label.english,
        also: shortcut.also,
        restsWhileTyping: false,
      ).matches(press))
        shortcut.command,
  ].firstOrNull;
  static Shortcut? forCommand(String command) => _byCommand[command];
}
