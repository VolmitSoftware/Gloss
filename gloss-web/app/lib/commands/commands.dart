import 'package:arcane_ui/arcane_ui.dart' hide CommandGroup;

import '../dialogs/settings_page.dart';
import '../frame/places.dart';
import '../frame/reading_order.dart';
import '../l10n/hui_localizations.dart';
import '../logic/multi_select.dart';
import '../model/hui_component.dart' show huiEditorComponentTypes;
import '../property/add_button.dart';
import '../property/part_tree.dart';
import '../property/specs.dart';
import '../session/editor_mode.dart';
import '../session/editor_session.dart';
import '../session/editor_ui.dart';
import '../session/open_workspace.dart';
import '../session/theme.dart';
import '../state/editor_store.dart';
import '../state/workspace.dart';
import 'arrange.dart';
import 'command.dart';

export 'command.dart';

/// What the editor can do right now. Search lists [all], and keys, menus and
/// buttons run the same functions by their id.
final class EditorCommands {
  EditorCommands(this._session);

  final EditorSession _session;

  EditorUi get _ui => _session.ui;
  OpenWorkspace? get _open => _session.open;

  Arrange? _arrange;

  /// What can be done with the selected components. Null without a menu.
  Arrange? get arrange {
    final EditorStore? store = _open?.store;
    if (store == null ||
        _ui.inWorld ||
        !store.isMenuDoc ||
        !store.hasActiveDocument) {
      return null;
    }
    return identical(_arrange?.store, store)
        ? _arrange
        : _arrange = Arrange(
            store,
            _session.messages,
            samples: () => _session.sample.texts(names: store.workspaceNames),
          );
  }

  void dispose() => _arrange = null;

  /// The command [id], or null while it cannot run.
  Command? find(String id) {
    for (final Command command in all) {
      if (command.id == id) return command;
    }
    return _silent()[id];
  }

  /// Whether the command [id] can run now.
  bool has(String id) => find(id) != null;

  /// False when it cannot run now.
  bool run(String id) {
    final Command? command = find(id);
    command?.run();
    return command != null;
  }

  /// Everything that can run now, in the order of Search.
  List<Command> get all => <Command>[
    ..._file(),
    ..._edit(),
    ..._selection(),
    ..._add(),
    ..._view(),
    ..._canvas(),
    ..._help(),
  ];

  List<Command> _file() {
    final OpenWorkspace? open = _open;
    final WorkspaceDoc? document = _session.showsDocument
        ? open!.workspace.active
        : null;
    final bool transfers =
        document != null && _session.documents.canTransfer(document);
    return <Command>[
      if (open != null) ...<Command>[
        if (!open.readOnly) ...<Command>[
          Command(
            'file.new',
            huiText('New document'),
            CommandGroup.file,
            _session.dialogs.newDocument,
            icon: ArcaneIcon.filePlus,
            also: 'blank create random template starter example',
          ),
          Command(
            'file.import',
            huiText('Import'),
            CommandGroup.file,
            _session.dialogs.import,
            icon: ArcaneIcon.fileInput,
            also: 'open load file json bundle workspace restore backup',
          ),
        ],
        if (_session.documents.canOpenExamples)
          Command(
            'file.examples',
            huiText('Open the example set'),
            CommandGroup.file,
            _session.documents.openExamples,
            icon: ArcaneIcon.layers,
            also: 'demo world samples try',
          ),
        if (transfers) ...<Command>[
          Command(
            'file.download',
            huiText('Export'),
            CommandGroup.file,
            _session.documents.download,
            icon: ArcaneIcon.download,
            also: 'save download json file',
          ),
          Command(
            'file.copy',
            huiText('Copy JSON'),
            CommandGroup.file,
            _session.documents.copyJson,
            icon: ArcaneIcon.clipboardCopy,
            also: 'clipboard',
          ),
        ],
        Command(
          'file.workspace',
          huiText('Export workspace bundle'),
          CommandGroup.file,
          () => _session.dialogs.export(whole: true),
          icon: ArcaneIcon.folderOutput,
          also: 'backup download',
        ),
        Command(
          'file.images',
          huiText('Images'),
          CommandGroup.file,
          _session.dialogs.images,
          icon: ArcaneIcon.images,
          also: 'upload texture library zip',
        ),
        if (document != null)
          Command(
            'file.link',
            huiText('Copy link'),
            CommandGroup.file,
            _session.documents.copyLink,
            icon: ArcaneIcon.link,
            also: 'address share',
          ),
        if (open.isServer && document != null)
          Command(
            'file.versions',
            huiText('Server versions'),
            CommandGroup.file,
            () => _session.dialogs.versions(document.id),
            icon: ArcaneIcon.history,
            also: 'history restore',
          ),
        if (_session.attention.publish?.ready ?? false)
          Command(
            'file.publish',
            huiText('Publish'),
            CommandGroup.file,
            () => _session.publish(),
            icon: ArcaneIcon.cloudUpload,
            also: 'sync server send',
          ),
      ],
      Command(
        'file.pair',
        huiText('Pair a server'),
        CommandGroup.file,
        _session.dialogs.pair,
        icon: ArcaneIcon.link,
        also: 'link connect',
      ),
      Command(
        'file.server',
        huiText('Servers'),
        CommandGroup.file,
        _session.dialogs.settings,
        icon: ArcaneIcon.server,
        also: 'sync pairing connection forget',
      ),
      if (open != null)
        Command(
          'file.erase',
          huiText('Erase all local data'),
          CommandGroup.file,
          () => _session.dialogs.settings(SettingsPage.storage),
          icon: ArcaneIcon.trash2,
          also: 'reset clear storage',
        ),
      Command(
        'file.start',
        huiText('Start page'),
        CommandGroup.file,
        () => _session.go('#/'),
        icon: ArcaneIcon.house,
        also: 'home',
      ),
    ];
  }

  List<Command> _edit() {
    final OpenWorkspace? open = _open;
    if (open == null || !open.store.hasActiveDocument) {
      return const <Command>[];
    }
    final EditorStore store = open.store;
    final OpenPart? part = _session.openPart;
    final int selected = !_ui.inWorld && store.isMenuDoc
        ? store.selectionIds.length
        : 0;
    final bool shown = _session.showsDocument;
    final bool entry = shown && part != null && part.isEntry && !open.locked;
    return <Command>[
      if (store.canUndo && !open.locked)
        Command(
          'edit.undo',
          undoText(store),
          CommandGroup.edit,
          store.performUndo,
          icon: ArcaneIcon.undo,
        ),
      if (store.canRedo && !open.locked)
        Command(
          'edit.redo',
          redoText(store),
          CommandGroup.edit,
          store.performRedo,
          icon: ArcaneIcon.redo,
        ),
      if (selected > 0 && !open.locked) ...<Command>[
        Command(
          'edit.duplicate',
          huiText('Duplicate {selectionNoun}', <String, Object?>{
            'selectionNoun': _selectionNoun(selected),
          }),
          CommandGroup.edit,
          () => arrange?.duplicate(),
          icon: ArcaneIcon.copy,
        ),
        Command(
          'edit.delete',
          huiText('Delete {selectionNoun}', <String, Object?>{
            'selectionNoun': _selectionNoun(selected),
          }),
          CommandGroup.edit,
          () => arrange?.delete(),
          icon: ArcaneIcon.trash2,
        ),
      ] else if (entry) ...<Command>[
        Command(
          'edit.duplicate',
          huiText('Duplicate {name}', <String, Object?>{
            'name': part.line.name,
          }),
          CommandGroup.edit,
          () => _session.parts?.duplicate(part),
          icon: ArcaneIcon.copy,
        ),
        Command(
          'edit.delete',
          huiText('Delete {name}', <String, Object?>{'name': part.line.name}),
          CommandGroup.edit,
          () => _session.parts?.delete(part),
          icon: ArcaneIcon.trash2,
        ),
      ],
      if (shown && !open.readOnly) ...<Command>[
        Command(
          'edit.rename',
          huiText('Rename {name}', <String, Object?>{
            'name': open.workspace.active!.title,
          }),
          CommandGroup.edit,
          () => _ui.rename(open.workspace.activeId!),
          icon: ArcaneIcon.pencil,
          also: 'title name',
        ),
        if (_session.advanced &&
            store.docType.hasRuntimeId &&
            store.docType.fixedRuntimeId == null)
          Command(
            'edit.runtime_id',
            huiText('Change runtime id'),
            CommandGroup.edit,
            () => _session.dialogs.runtimeId(open.workspace.activeId!),
            icon: ArcaneIcon.idCard,
          ),
        Command(
          'edit.move',
          huiText('Move to folder'),
          CommandGroup.edit,
          () => _session.dialogs.move(<String>[open.workspace.activeId!]),
          icon: ArcaneIcon.folderInput,
        ),
      ],
    ];
  }

  List<Command> _selection() {
    final Arrange? arrange = this.arrange;
    final EditorStore? store = _open?.store;
    if (arrange == null || store == null) return const <Command>[];
    final bool some = store.selectionIds.isNotEmpty && !_open!.locked;
    return <Command>[
      if (store.lookComponents.isNotEmpty)
        Command(
          'selection.all',
          huiText('Select all components'),
          CommandGroup.selection,
          store.selectAll,
          icon: ArcaneIcon.listChecks,
          also: 'every everything multi',
        ),
      if (store.selectionIds.isNotEmpty)
        Command(
          'selection.none',
          store.selectionIds.length > 1
              ? huiText('Deselect all')
              : huiText('Deselect'),
          CommandGroup.selection,
          () => store.select(null),
          icon: ArcaneIcon.x,
        ),
      if (some && arrange.canAlign)
        for (final HuiAlign align in HuiAlign.values)
          Command(
            'selection.align.${align.name}',
            alignLabel(align),
            CommandGroup.selection,
            () => arrange.align(align),
            icon: alignIcon(align),
            also: 'flush edge arrange',
          ),
      if (some && arrange.canDistribute) ...<Command>[
        Command(
          'selection.distribute.horizontal',
          huiText('Distribute horizontally'),
          CommandGroup.selection,
          () => arrange.distribute(HuiAxis.horizontal),
          icon: ArcaneIcon.alignHorizontalDistributeCenter,
          also: 'space even gap arrange',
        ),
        Command(
          'selection.distribute.vertical',
          huiText('Distribute vertically'),
          CommandGroup.selection,
          () => arrange.distribute(HuiAxis.vertical),
          icon: ArcaneIcon.alignVerticalDistributeCenter,
          also: 'space even gap arrange',
        ),
      ],
      if (some)
        for (final HuiZOrder order in HuiZOrder.values)
          Command(
            'selection.${order.name}',
            restackLabel(order),
            CommandGroup.selection,
            () => arrange.restack(order),
            icon: restackIcon(order),
            also: 'depth z draw order stack layer',
          ),
    ];
  }

  /// What "+" in Contents offers, here with the whole name.
  List<Command> _add() {
    final OpenWorkspace? open = _open;
    if (open == null || open.locked || !_session.showsDocument) {
      return const <Command>[];
    }
    if (open.store.isMenuDoc) {
      return <Command>[
        for (final String type in huiEditorComponentTypes)
          Command(
            'add.$type',
            addText(componentTypeLabel(type)),
            CommandGroup.add,
            () => open.store.addComponent(type),
            icon: ArcaneIcon.plus,
            also: '$type component new',
          ),
      ];
    }
    final PartTree? parts = _session.parts;
    if (parts == null) return const <Command>[];
    return <Command>[
      for (final PartGroup group in parts.groups)
        for (final (int index, PartAdd add) in group.add.indexed)
          if (_session.advanced || !add.advanced)
            Command(
              'add.${group.id}.$index',
              addText(add.label.text),
              CommandGroup.add,
              () => _session.parts?.add(group, add),
              icon: add.icon ?? ArcaneIcon.plus,
              also: '${group.label.text} new',
            ),
    ];
  }

  List<Command> _view() {
    final EditorStore? store = _open?.store;
    return <Command>[
      if (_open != null && !_ui.inWorld)
        Command(
          'view.world',
          huiText('World'),
          CommandGroup.view,
          _session.showWorld,
          icon: ArcaneIcon.earth,
          also: 'walk try everything',
        ),
      if (store != null && _session.showsDocument)
        for (final EditorView view in EditorView.values)
          if (store.supportsView(view))
            Command(
              viewCommand(view),
              viewLabel(view),
              CommandGroup.view,
              () => _session.showView(view),
              icon: viewIcon(view),
              also: 'tab',
            ),
      if (_open != null) ...<Command>[
        Command(
          'view.side',
          _ui.sideShown ? huiText('Hide library') : huiText('Show library'),
          CommandGroup.view,
          _ui.toggleSide,
          icon: sideColumnIcon(_session),
          also: 'column panel',
        ),
        if (_session.hasDock)
          Command(
            'view.dock',
            _session.dockText,
            CommandGroup.view,
            _ui.toggleDock,
            icon: dockIcon(_session),
            also: 'column panel inspector',
          ),
      ],
      for (final ThemeChoice choice in ThemeChoice.values)
        if (choice != _session.themeChoice)
          Command(
            'view.theme.${choice.name}',
            '${huiText('Appearance')}: ${choice.label}',
            CommandGroup.view,
            () => _session.setTheme(choice),
            icon: choice.icon,
            also: 'theme dark light',
          ),
      for (final EditorMode mode in EditorMode.values)
        if (mode != _session.mode)
          Command(
            'view.mode.${mode.name}',
            '${huiText('Mode')}: ${mode.label}',
            CommandGroup.view,
            () => _session.setMode(mode),
            icon: ArcaneIcon.slidersHorizontal,
            also: 'simple advanced',
          ),
      for (final HuiLocale locale in huiSupportedLocales)
        if (locale.code != _session.locale)
          Command(
            'view.language.${locale.code}',
            '${huiText('Language')}: ${locale.nativeName}',
            CommandGroup.view,
            () => _session.setLocale(locale.code),
            icon: ArcaneIcon.languages,
            also: 'language translation ${locale.englishName}',
          ),
    ];
  }

  List<Command> _canvas() {
    final EditorStore? store = _open?.store;
    if (store == null ||
        _ui.inWorld ||
        !store.isMenuDoc ||
        !store.hasActiveDocument) {
      return const <Command>[];
    }
    return <Command>[
      Command(
        'canvas.grid',
        store.showGrid
            ? huiText('Hide block grid')
            : huiText('Show block grid'),
        CommandGroup.canvas,
        () => store.showGrid = !store.showGrid,
        icon: ArcaneIcon.grid3x3,
      ),
      Command(
        'canvas.snap',
        store.snapToGrid
            ? huiText('Disable snapping')
            : huiText('Enable snapping'),
        CommandGroup.canvas,
        () => store.snapToGrid = !store.snapToGrid,
        icon: ArcaneIcon.magnet,
        also: 'grid align',
      ),
      Command(
        'canvas.hitboxes',
        store.showHitboxes
            ? huiText('Hide hitboxes')
            : huiText('Show hitboxes'),
        CommandGroup.canvas,
        () => store.showHitboxes = !store.showHitboxes,
        icon: ArcaneIcon.square,
        also: 'click bounds',
      ),
      Command(
        'canvas.anchors',
        store.showAnchors ? huiText('Hide anchors') : huiText('Show anchors'),
        CommandGroup.canvas,
        () => store.showAnchors = !store.showAnchors,
        icon: ArcaneIcon.mousePointer,
        also: 'offset origin',
      ),
      if (_session.advanced)
        Command(
          'canvas.trueRender',
          store.trueRender
              ? huiText('Show authored positions')
              : huiText('Show real in-game positions'),
          CommandGroup.canvas,
          () => store.trueRender = !store.trueRender,
          icon: ArcaneIcon.maximize,
          also: 'bias offset display entity',
        ),
    ];
  }

  List<Command> _help() => <Command>[
    if (_open != null)
      Command(
        'help.problems',
        huiText('Problems'),
        CommandGroup.help,
        () => _ui.problemsOpen = !_ui.problemsOpen,
        icon: ArcaneIcon.triangleAlert,
        also: 'errors warnings validation issues',
      ),
    Command(
      'help.help',
      huiText('Help'),
      CommandGroup.help,
      _session.dialogs.help,
      icon: ArcaneIcon.circleQuestionMark,
      also: 'docs guide colours formatting minimessage',
    ),
    Command(
      'help.shortcuts',
      huiText('Keyboard shortcuts'),
      CommandGroup.help,
      _session.dialogs.shortcuts,
      icon: ArcaneIcon.keyboard,
      also: 'keys chord binding',
    ),
    if (_open != null)
      Command(
        'help.tour',
        huiText('Guided tour'),
        CommandGroup.help,
        () => _ui.tourOpen = true,
        icon: ArcaneIcon.compass,
        also: 'onboarding intro walkthrough first',
      ),
    Command(
      'help.settings',
      huiText('Settings'),
      CommandGroup.help,
      _session.dialogs.settings,
      icon: ArcaneIcon.settings,
      also: 'preferences reset storage servers',
    ),
  ];

  /// What only keys run: a list of commands has no use for them.
  Map<String, Command> _silent() => <String, Command>{
    for (final Command command in <Command>[
      if (_open case final OpenWorkspace open) ...<Command>[
        Command(
          'search.open',
          huiText('Search'),
          CommandGroup.view,
          () => _ui.searchOpen = !_ui.searchOpen,
          icon: ArcaneIcon.search,
        ),
        Command(
          'library.find',
          huiText('Search the library'),
          CommandGroup.view,
          () {
            _ui.showTab(SideTab.library);
            _session.focus(Places.librarySearch);
          },
        ),
        Command('file.save', huiText('Save now'), CommandGroup.file, () {
          _save(open);
        }),
        Command('edit.find', huiText('Search settings'), CommandGroup.edit, () {
          _find(open);
        }),
        Command(
          'view.pane.next',
          huiText('Next pane'),
          CommandGroup.view,
          () => _pane(1),
        ),
        Command(
          'view.pane.previous',
          huiText('Previous pane'),
          CommandGroup.view,
          () => _pane(-1),
        ),
      ],
    ])
      command.id: command,
  };

  void _save(OpenWorkspace open) {
    if (open.readOnly) return;
    if (open.store.view == EditorView.code && open.hasDraft) {
      open.applyDraft();
      return;
    }
    open.store.flushAutosave();
    if (open.workspace.lastError == null) {
      _session.messages.done(huiText('Saved'), slot: 'save');
    }
  }

  /// The filter of Properties where Properties shows, else the text of Code.
  void _find(OpenWorkspace open) {
    final EditorStore store = open.store;
    if (!_session.showsDocument) return;
    if (_ui.inWorld) {
      _ui.sideCovers
          ? _ui.frontPage = EditorUi.propertiesPage
          : _ui.showDock(true);
      return _session.focus(Places.settingsSearch);
    }
    if (store.view == EditorView.code) {
      _session.focus(Places.code);
      return;
    }
    if (store.view != EditorView.properties) {
      if (_ui.sideCovers || _session.dockContent != DockContent.properties) {
        _session.showView(EditorView.properties);
      } else {
        _ui
          ..dockPage = EditorUi.propertiesPage
          ..showDock(true);
      }
    }
    _session.focus(Places.settingsSearch);
  }

  void _pane(int step) {
    final PageWindow? window = _session.window;
    if (window == null) return;
    final List<String> panes = <String>[
      Places.toolbar,
      if (_ui.sideShown) Places.side,
      Places.middle,
      if (_session.hasDock && _ui.dockShown) Places.dock,
      if (_ui.problemsOpen) Places.problems,
    ];
    final int at = panes.indexOf(_session.focusedPane ?? '');
    final String next =
        panes[at < 0 && step < 0
            ? panes.length - 1
            : (at + step) % panes.length];
    _session.focusedPane = next;
    window.moveFocus(<String>[next], 1);
  }

  static String _selectionNoun(int selected) => huiPlural(
    'shell.selection-noun',
    selected,
    oneEnglish: 'selected component',
    otherEnglish: '{count} selected components',
  );
}

String undoText(EditorStore store) => switch (store.undoLabel) {
  final String action => huiText('Undo {action}', <String, Object?>{
    'action': action,
  }),
  null => huiText('Undo'),
};

String redoText(EditorStore store) => switch (store.redoLabel) {
  final String action => huiText('Redo {action}', <String, Object?>{
    'action': action,
  }),
  null => huiText('Redo'),
};

String viewLabel(EditorView view) => switch (view) {
  EditorView.visual => huiText('Design'),
  EditorView.properties => huiText('Properties'),
  EditorView.preview => huiText('Play'),
  EditorView.code => huiText('Code'),
};

String viewCommand(EditorView view) => switch (view) {
  EditorView.visual => 'view.design',
  EditorView.properties => 'view.properties',
  EditorView.preview => 'view.play',
  EditorView.code => 'view.code',
};

IconData viewIcon(EditorView view) => switch (view) {
  EditorView.visual => ArcaneIcon.pencil,
  EditorView.properties => ArcaneIcon.slidersHorizontal,
  EditorView.preview => ArcaneIcon.play,
  EditorView.code => ArcaneIcon.code,
};

/// A vertical rule means that the components line up from left to right, and
/// the other way round.
IconData alignIcon(HuiAlign align) => switch (align) {
  HuiAlign.left => ArcaneIcon.alignStartVertical,
  HuiAlign.centerX => ArcaneIcon.alignCenterVertical,
  HuiAlign.right => ArcaneIcon.alignEndVertical,
  HuiAlign.top => ArcaneIcon.alignStartHorizontal,
  HuiAlign.middleY => ArcaneIcon.alignCenterHorizontal,
  HuiAlign.bottom => ArcaneIcon.alignEndHorizontal,
};

IconData restackIcon(HuiZOrder order) => switch (order) {
  HuiZOrder.forward => ArcaneIcon.arrowUp,
  HuiZOrder.backward => ArcaneIcon.arrowDown,
  HuiZOrder.toFront => ArcaneIcon.bringToFront,
  HuiZOrder.toBack => ArcaneIcon.sendToBack,
};
